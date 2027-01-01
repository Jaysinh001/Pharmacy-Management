import 'dart:convert';
import 'dart:typed_data';
import 'package:admin/models/csv_import_models.dart';
import 'package:admin/models/inventory_batch.dart';
import 'package:admin/models/product.dart';
import 'package:admin/models/sale_record.dart';
import 'package:admin/models/store_config.dart';
import 'package:admin/services/import_service.dart';
import 'package:admin/services/reports_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final refNow = DateTime(2027, 1, 1);

  InventoryBatch makeBatch({
    required String id,
    required String batchNumber,
    required int daysFromNow,
    required int qty,
    String status = 'active',
  }) {
    return InventoryBatch(
      id: id,
      productId: 'prod-1',
      batchNumber: batchNumber,
      expiryDate: refNow.add(Duration(days: daysFromNow)),
      quantity: qty,
      purchasePrice: 10,
      ptr: 20,
      ptc: 25,
      supplierName: 'Acme Meds',
      status: status,
      createdAt: refNow,
      updatedAt: refNow,
    );
  }

  Product makeProduct({
    String id = 'prod-1',
    String name = 'Azithral 500',
    int stock = 40,
  }) {
    return Product(
      id: id,
      name: name,
      genericName: 'Azithromycin 500 mg',
      brandName: 'Azithral',
      manufacturer: 'Alembic',
      category: 'Antibiotic',
      packSize: '5 Tablets',
      composition: 'Azithromycin 500 mg',
      barcodes: const ['8901234500035'],
      requiresPrescription: true,
      defaultPtr: 95,
      defaultPtc: 119,
      totalSellableStock: stock,
      isActive: true,
      searchKeywords: '',
      createdAt: refNow,
      updatedAt: refNow,
    );
  }

  group('FEFO batch selection & expiry alerts', () {
    test('selects earliest-expiring non-expired active batch first and splits across batches', () {
      final batches = [
        makeBatch(id: 'b-expired', batchNumber: 'EXP1', daysFromNow: -5, qty: 100),
        makeBatch(id: 'b-late', batchNumber: 'LATE', daysFromNow: 180, qty: 30),
        makeBatch(id: 'b-early', batchNumber: 'EARLY', daysFromNow: 20, qty: 10),
        makeBatch(id: 'b-depleted', batchNumber: 'DEP', daysFromNow: 10, qty: 0, status: 'depleted'),
      ];

      final plan = InventoryBatch.planFefoDeduction(
        batches: batches,
        requestedQuantity: 15,
        now: refNow,
      );

      expect(plan.length, 2);
      expect(plan[0].batch.id, 'b-early');
      expect(plan[0].quantity, 10);
      expect(plan[1].batch.id, 'b-late');
      expect(plan[1].quantity, 5);
    });

    test('honors manual batch override when batch is valid and non-expired', () {
      final batches = [
        makeBatch(id: 'b-early', batchNumber: 'EARLY', daysFromNow: 20, qty: 10),
        makeBatch(id: 'b-late', batchNumber: 'LATE', daysFromNow: 180, qty: 30),
      ];

      final plan = InventoryBatch.planFefoDeduction(
        batches: batches,
        requestedQuantity: 8,
        now: refNow,
        preferredBatchId: 'b-late',
      );

      expect(plan.length, 1);
      expect(plan.first.batch.id, 'b-late');
      expect(plan.first.quantity, 8);
    });

    test('rejects insufficient non-expired stock', () {
      final batches = [
        makeBatch(id: 'b-expired', batchNumber: 'EXP1', daysFromNow: 0, qty: 50),
        makeBatch(id: 'b-ok', batchNumber: 'OK1', daysFromNow: 45, qty: 5),
      ];

      expect(
        () => InventoryBatch.planFefoDeduction(
          batches: batches,
          requestedQuantity: 6,
          now: refNow,
        ),
        throwsStateError,
      );
    });

    test('classifies 30/60/90 day expiry buckets accurately', () {
      expect(
        makeBatch(id: '1', batchNumber: 'A', daysFromNow: 0, qty: 1)
            .expiryBucketAt(refNow),
        ExpiryBucket.expired,
      );
      expect(
        makeBatch(id: '2', batchNumber: 'B', daysFromNow: 30, qty: 1)
            .expiryBucketAt(refNow),
        ExpiryBucket.days30,
      );
      expect(
        makeBatch(id: '3', batchNumber: 'C', daysFromNow: 45, qty: 1)
            .expiryBucketAt(refNow),
        ExpiryBucket.days60,
      );
      expect(
        makeBatch(id: '4', batchNumber: 'D', daysFromNow: 85, qty: 1)
            .expiryBucketAt(refNow),
        ExpiryBucket.days90,
      );
      expect(
        makeBatch(id: '5', batchNumber: 'E', daysFromNow: 120, qty: 1)
            .expiryBucketAt(refNow),
        ExpiryBucket.safe,
      );
    });
  });

  group('CSV dry-run validation & reporting', () {
    test('parses CSV and validates hospital-mode mandatory fields and errors', () {
      const csvText =
          'Barcode,Medicine Name,Generic,Brand,Manufacturer,Batch,Expiry,Qty,PTR,PTC\n'
          '8901234500035,Azithral 500,Azithromycin,Azithral,Alembic,B101,2027-12-31,20,95,119\n'
          '8909999999999,New Med,,,,B102,bad-date,0,,\n';
      final sheet = ImportService.parseFileBytes(
        bytes: Uint8List.fromList(utf8.encode(csvText)),
        fileName: 'stock.csv',
      );
      final mapping = ImportService.autoDetectMapping(sheet.headers);

      final hospitalConfig = StoreConfig(
        pharmacyName: 'Hospital Pharmacy',
        registeredName: 'Hospital Trust',
        address: 'Lucknow',
        phone: '1234567890',
        email: 'a@b.com',
        licenceHolderName: 'Holder',
        form20Number: 'F20',
        form21Number: 'F21',
        pharmacist: const PharmacistProfile(
          name: 'Pharm',
          registrationNumber: 'UPPC-1',
          photoUrlOrData: '',
        ),
        storeMode: 'hospital',
        retailShowPricing: true,
        snapshotCacheHours: 24,
        returnPolicyText: '',
        theme: const StoreThemeConfig(
          primaryColor: '#0F766E',
          accentColor: '#0284C7',
          logoUrl: '',
          fontPreset: 'system-clean',
        ),
      );

      final preview = ImportService.validateDryRun(
        sheet: sheet,
        mapping: mapping,
        mode: ImportMode.stockReceipt,
        storeConfig: hospitalConfig,
        existingProducts: [makeProduct()],
      );

      expect(preview.length, 2);
      expect(preview[0].isValid, isTrue);
      expect(preview[1].severity, ValidationSeverity.error);
      expect(preview[1].messages.length, greaterThanOrEqualTo(4));
    });

    test('summarizes monthly revenue and searches product fields', () {
      final prod = makeProduct();
      expect(prod.matchesQuery('alembic 8901234500035'), isTrue);
      expect(prod.matchesQuery('paracetamol'), isFalse);

      final summary = ReportsService.summarizeMonth('2027-01', [
        SaleRecord(
          id: 's1',
          saleNumber: 'BILL-1',
          source: 'barcode_scan',
          items: const [
            SaleLineItem(
              productId: 'prod-1',
              productName: 'Azithral 500',
              batchId: 'b1',
              batchNumber: 'B1',
              qty: 2,
              unitPtc: 119,
              lineTotal: 238,
            ),
          ],
          totalAmount: 238,
          soldByUid: 'u1',
          soldByName: 'Staff',
          soldByRole: 'staff',
          createdAt: refNow,
          monthKey: '2027-01',
        ),
      ]);

      expect(summary.totalRevenue, 238);
      expect(summary.billCount, 1);
      expect(summary.totalUnitsSold, 2);
      expect(summary.barcodeBills, 1);
    });
  });
}
