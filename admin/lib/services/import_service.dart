import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import '../models/app_user.dart';
import '../models/csv_import_models.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import 'inventory_service.dart';
import 'sales_service.dart';

class ImportService {
  final FirebaseFirestore _db;
  final InventoryService _inventoryService;
  final SalesService _salesService;

  ImportService({
    FirebaseFirestore? db,
    InventoryService? inventoryService,
    SalesService? salesService,
  })  : _db = db ?? FirebaseFirestore.instance,
        _inventoryService = inventoryService ?? InventoryService(db: db),
        _salesService = salesService ?? SalesService(db: db);

  static ParsedSpreadsheet parseFileBytes({
    required Uint8List bytes,
    required String fileName,
  }) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
      return _parseExcel(bytes);
    }
    return _parseCsv(bytes);
  }

  static ParsedSpreadsheet _parseCsv(Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    if (text.isEmpty) {
      return const ParsedSpreadsheet(headers: [], rows: []);
    }
    final rawRows = const CsvToListConverter(
      shouldParseNumbers: false,
      eol: '\n',
    ).convert(text.replaceAll('\r\n', '\n'));
    if (rawRows.isEmpty) {
      return const ParsedSpreadsheet(headers: [], rows: []);
    }
    final headers = rawRows.first.map((e) => e.toString().trim()).toList();
    final rows = rawRows
        .skip(1)
        .map((r) => r.map((e) => e.toString().trim()).toList())
        .where((r) => r.any((cell) => cell.isNotEmpty))
        .toList();
    return ParsedSpreadsheet(headers: headers, rows: rows);
  }

  static ParsedSpreadsheet _parseExcel(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) {
      return const ParsedSpreadsheet(headers: [], rows: []);
    }
    final firstSheet = excel.tables.values.first;
    final sheetRows = firstSheet.rows;
    if (sheetRows.isEmpty) {
      return const ParsedSpreadsheet(headers: [], rows: []);
    }
    final headers = sheetRows.first.map(_cellToString).toList();
    final rows = sheetRows
        .skip(1)
        .map((r) => r.map(_cellToString).toList())
        .where((r) => r.any((cell) => cell.isNotEmpty))
        .toList();
    return ParsedSpreadsheet(headers: headers, rows: rows);
  }

  static String _cellToString(Data? cell) {
    final value = cell?.value;
    if (value == null) return '';
    return switch (value) {
      TextCellValue(:final value) => value.toString().trim(),
      IntCellValue(:final value) => value.toString(),
      DoubleCellValue(:final value) => value.toString(),
      BoolCellValue(:final value) => value ? 'true' : 'false',
      DateCellValue(:final year, :final month, :final day) =>
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
      DateTimeCellValue(:final year, :final month, :final day) =>
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
      _ => value.toString().trim(),
    };
  }

  static ImportColumnMapping autoDetectMapping(List<String> headers) {
    int? findCol(List<String> needles) {
      for (var i = 0; i < headers.length; i++) {
        final h = headers[i].toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        for (final needle in needles) {
          if (h == needle || h.contains(needle)) return i;
        }
      }
      return null;
    }

    return ImportColumnMapping(
      barcodeCol: findCol(['barcode', 'sku', 'ean', 'upc', 'itemcode']),
      nameCol: findCol(['productname', 'medicinename', 'itemname', 'name', 'item']),
      genericCol: findCol(['generic', 'salt', 'composition']),
      brandCol: findCol(['brand']),
      manufacturerCol: findCol(['manufacturer', 'mfg', 'company']),
      categoryCol: findCol(['category', 'group', 'type']),
      packCol: findCol(['pack', 'packsize', 'packing', 'unit']),
      rxCol: findCol(['rx', 'prescription', 'requiresprescription', 'schedule']),
      batchNumberCol: findCol(['batch', 'batchno', 'batchnumber', 'lot']),
      expiryDateCol: findCol(['expiry', 'expdate', 'expirydate', 'exp']),
      qtyCol: findCol(['qty', 'quantity', 'units', 'stock', 'soldqty']),
      ptrCol: findCol(['ptr', 'mrp', 'retailprice']),
      ptcCol: findCol(['ptc', 'rate', 'sellingprice', 'price', 'unitprice']),
      supplierCol: findCol(['supplier', 'vendor', 'distributor']),
      saleNumberCol: findCol(['salenumber', 'billno', 'invoiceno', 'bill']),
    );
  }

  static DateTime? parseFlexibleDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso;

    // DD/MM/YYYY or DD-MM-YYYY
    final dmy = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(trimmed);
    if (dmy != null) {
      final d = int.parse(dmy.group(1)!);
      final m = int.parse(dmy.group(2)!);
      final y = int.parse(dmy.group(3)!);
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    // MM/YYYY or MM-YYYY (last day of expiry month)
    final my = RegExp(r'^(\d{1,2})[/-](\d{4})$').firstMatch(trimmed);
    if (my != null) {
      final m = int.parse(my.group(1)!);
      final y = int.parse(my.group(2)!);
      if (m >= 1 && m <= 12) {
        return DateTime(y, m + 1, 0);
      }
    }
    return null;
  }

  static bool parseBoolHint(String raw) {
    final s = raw.trim().toLowerCase();
    return s == 'true' ||
        s == 'yes' ||
        s == 'y' ||
        s == '1' ||
        s == 'rx' ||
        s.contains('schedule');
  }

  /// Validates every row for dry-run preview before touching live Firestore.
  static List<ValidatedImportRow> validateDryRun({
    required ParsedSpreadsheet sheet,
    required ImportColumnMapping mapping,
    required ImportMode mode,
    required StoreConfig storeConfig,
    required List<Product> existingProducts,
  }) {
    String cell(List<String> row, int? col) {
      if (col == null || col < 0 || col >= row.length) return '';
      return row[col].trim();
    }

    final productByBarcode = <String, Product>{};
    final productByName = <String, Product>{};
    for (final p in existingProducts) {
      for (final b in p.barcodes) {
        productByBarcode[b.toLowerCase()] = p;
      }
      productByName[p.name.toLowerCase()] = p;
    }

    final results = <ValidatedImportRow>[];
    final now = DateTime.now();

    for (var idx = 0; idx < sheet.rows.length; idx++) {
      final row = sheet.rows[idx];
      final rowNum = idx + 2; // 1-indexed including header row
      final errors = <String>[];
      final warnings = <String>[];

      final barcode = cell(row, mapping.barcodeCol);
      final name = cell(row, mapping.nameCol);
      final genericName = cell(row, mapping.genericCol);
      final brandName = cell(row, mapping.brandCol);
      final manufacturer = cell(row, mapping.manufacturerCol);
      final category = cell(row, mapping.categoryCol);
      final packSize = cell(row, mapping.packCol);
      final rx = parseBoolHint(cell(row, mapping.rxCol));
      final batchNumber = cell(row, mapping.batchNumberCol);
      final rawExpiry = cell(row, mapping.expiryDateCol);
      final rawQty = cell(row, mapping.qtyCol);
      final rawPtr = cell(row, mapping.ptrCol);
      final rawPtc = cell(row, mapping.ptcCol);
      final supplierName = cell(row, mapping.supplierCol);
      final saleNumber = cell(row, mapping.saleNumberCol);

      final qty = int.tryParse(rawQty);
      if (qty == null || qty <= 0) {
        errors.add('Quantity must be a positive integer (got "$rawQty").');
      }

      final ptr = rawPtr.isEmpty ? 0.0 : double.tryParse(rawPtr);
      if (rawPtr.isNotEmpty && (ptr == null || ptr < 0)) {
        errors.add('Invalid PTR value "$rawPtr".');
      }

      final ptc = rawPtc.isEmpty ? 0.0 : double.tryParse(rawPtc);
      if (rawPtc.isNotEmpty && (ptc == null || ptc < 0)) {
        errors.add('Invalid PTC value "$rawPtc".');
      }

      DateTime? expiry;
      if (mode == ImportMode.stockReceipt) {
        if (name.isEmpty && barcode.isEmpty) {
          errors.add('Medicine name or barcode is required.');
        }
        if (batchNumber.isEmpty) {
          errors.add('Batch number is required for stock import.');
        }
        expiry = parseFlexibleDate(rawExpiry);
        if (expiry == null) {
          errors.add('Valid expiry date required (e.g. YYYY-MM-DD or DD/MM/YYYY).');
        } else if (!expiry.isAfter(DateTime(now.year, now.month, now.day))) {
          warnings.add('Batch is already expired and will not add sellable stock.');
        }

        final matched = (barcode.isNotEmpty ? productByBarcode[barcode.toLowerCase()] : null) ??
            (name.isNotEmpty ? productByName[name.toLowerCase()] : null);

        if (matched == null) {
          if (name.isEmpty) {
            errors.add('New product requires Medicine Name.');
          }
          if (storeConfig.isHospitalMode) {
            if (genericName.isEmpty) errors.add('Hospital mode requires Generic Name.');
            if (brandName.isEmpty) errors.add('Hospital mode requires Brand Name.');
            if (manufacturer.isEmpty) errors.add('Hospital mode requires Manufacturer.');
            if (rawPtr.isEmpty) errors.add('Hospital mode requires PTR.');
            if (rawPtc.isEmpty) errors.add('Hospital mode requires PTC.');
          }
        }
      } else {
        // posSales mode
        final matched = (barcode.isNotEmpty ? productByBarcode[barcode.toLowerCase()] : null) ??
            (name.isNotEmpty ? productByName[name.toLowerCase()] : null);
        if (matched == null) {
          errors.add('Product not found by barcode "$barcode" or name "$name".');
        } else if (qty != null && qty > matched.totalSellableStock) {
          errors.add(
            'Insufficient sellable stock for ${matched.name} (requested $qty, available ${matched.totalSellableStock}).',
          );
        }
      }

      final severity = errors.isNotEmpty
          ? ValidationSeverity.error
          : (warnings.isNotEmpty
              ? ValidationSeverity.warning
              : ValidationSeverity.valid);

      results.add(ValidatedImportRow(
        rowNumber: rowNum,
        severity: severity,
        messages: [...errors, ...warnings],
        barcode: barcode,
        name: name,
        genericName: genericName,
        brandName: brandName,
        manufacturer: manufacturer,
        category: category,
        packSize: packSize,
        requiresPrescription: rx,
        batchNumber: batchNumber,
        expiryDate: expiry,
        quantity: qty ?? 0,
        ptr: ptr ?? 0.0,
        ptc: ptc ?? 0.0,
        supplierName: supplierName,
        saleNumber: saleNumber,
      ));
    }
    return results;
  }

  /// Commits only valid rows from a dry-run preview into Firestore.
  Future<int> commitValidRows({
    required List<ValidatedImportRow> rows,
    required ImportMode mode,
    required List<Product> existingProducts,
    required AppUser actor,
  }) async {
    final validRows = rows.where((r) => r.isValid).toList();
    if (validRows.isEmpty) {
      throw StateError('No valid rows to commit.');
    }

    final productByBarcode = <String, Product>{};
    final productByName = <String, Product>{};
    for (final p in existingProducts) {
      for (final b in p.barcodes) {
        productByBarcode[b.toLowerCase()] = p;
      }
      productByName[p.name.toLowerCase()] = p;
    }

    var committed = 0;

    if (mode == ImportMode.stockReceipt) {
      for (final row in validRows) {
        var product = (row.barcode.isNotEmpty
                ? productByBarcode[row.barcode.toLowerCase()]
                : null) ??
            (row.name.isNotEmpty ? productByName[row.name.toLowerCase()] : null);

        if (product == null) {
          final now = DateTime.now();
          final newProduct = Product(
            id: '',
            name: row.name,
            genericName: row.genericName,
            brandName: row.brandName,
            manufacturer: row.manufacturer,
            category: row.category,
            packSize: row.packSize,
            composition: '',
            barcodes: row.barcode.isNotEmpty ? [row.barcode] : const [],
            requiresPrescription: row.requiresPrescription,
            defaultPtr: row.ptr,
            defaultPtc: row.ptc,
            totalSellableStock: 0,
            isActive: true,
            searchKeywords: '',
            createdAt: now,
            updatedAt: now,
          );
          final newId = await _inventoryService.saveProduct(
            product: newProduct,
            isCreate: true,
          );
          product = Product(
            id: newId,
            name: newProduct.name,
            genericName: newProduct.genericName,
            brandName: newProduct.brandName,
            manufacturer: newProduct.manufacturer,
            category: newProduct.category,
            packSize: newProduct.packSize,
            composition: newProduct.composition,
            barcodes: newProduct.barcodes,
            requiresPrescription: newProduct.requiresPrescription,
            defaultPtr: newProduct.defaultPtr,
            defaultPtc: newProduct.defaultPtc,
            totalSellableStock: 0,
            isActive: true,
            searchKeywords: '',
            createdAt: now,
            updatedAt: now,
          );
          for (final b in product.barcodes) {
            productByBarcode[b.toLowerCase()] = product;
          }
          productByName[product.name.toLowerCase()] = product;
        }

        final now = DateTime.now();
        final batch = InventoryBatch(
          id: '',
          productId: product.id,
          batchNumber: row.batchNumber,
          expiryDate: row.expiryDate!,
          quantity: row.quantity,
          purchasePrice: 0.0,
          ptr: row.ptr > 0 ? row.ptr : product.defaultPtr,
          ptc: row.ptc > 0 ? row.ptc : product.defaultPtc,
          supplierName: row.supplierName,
          status: 'active',
          createdAt: now,
          updatedAt: now,
        );

        await _inventoryService.addBatch(
          batch: batch,
          actor: actor,
          reason: 'CSV/Excel stock import (Row ${row.rowNumber})',
        );
        committed++;
      }
    } else {
      // Group POS sales rows by saleNumber (or single import batch bill)
      final grouped = <String, List<CartLineRequest>>{};
      for (final row in validRows) {
        final product = (row.barcode.isNotEmpty
                ? productByBarcode[row.barcode.toLowerCase()]
                : null) ??
            productByName[row.name.toLowerCase()]!;
        final key = row.saleNumber.isNotEmpty
            ? row.saleNumber
            : 'POS-IMPORT-${DateTime.now().millisecondsSinceEpoch}';
        grouped.putIfAbsent(key, () => []).add(CartLineRequest(
              product: product,
              quantity: row.quantity,
              unitPtcOverride: row.ptc > 0 ? row.ptc : null,
            ));
      }

      for (final entry in grouped.entries) {
        await _salesService.completeBarcodeSale(
          cartLines: entry.value,
          actor: actor,
          source: 'pos_import',
          customSaleNumber: entry.key,
        );
        committed += entry.value.length;
      }

      // Ensure reference to _db isn't unused
      assert(_db.app.name.isNotEmpty);
    }

    return committed;
  }
}
