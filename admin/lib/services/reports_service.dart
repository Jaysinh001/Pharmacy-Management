import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/formatters.dart';
import '../models/audit_log_entry.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/store_config.dart';

class MonthlyRevenueSummary {
  final String monthKey;
  final double totalRevenue;
  final int billCount;
  final int totalUnitsSold;
  final int barcodeBills;
  final int posImportBills;

  const MonthlyRevenueSummary({
    required this.monthKey,
    required this.totalRevenue,
    required this.billCount,
    required this.totalUnitsSold,
    required this.barcodeBills,
    required this.posImportBills,
  });
}

class DailySalesPoint {
  final DateTime date;
  final double revenue;
  final int bills;

  const DailySalesPoint({
    required this.date,
    required this.revenue,
    required this.bills,
  });
}

class ReportsService {
  final FirebaseFirestore _db;

  ReportsService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// Admin-only: streams recent sales over the last [days] days for dashboard charts.
  Stream<List<SaleRecord>> streamRecentSales({int days = 7}) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));
    return _db
        .collection('sales')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(SaleRecord.fromFirestore).toList());
  }

  /// Pure helper to bucket sales into consecutive daily points for charts.
  static List<DailySalesPoint> buildDailySalesSeries(
    List<SaleRecord> sales, {
    int days = 7,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final buckets = <DateTime, ({double rev, int bills})>{};
    for (var i = days - 1; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      buckets[d] = (rev: 0.0, bills: 0);
    }
    for (final s in sales) {
      final local = s.createdAt.toLocal();
      final key = DateTime(local.year, local.month, local.day);
      final cur = buckets[key];
      if (cur != null) {
        buckets[key] = (rev: cur.rev + s.totalAmount, bills: cur.bills + 1);
      }
    }
    return buckets.entries
        .map((e) => DailySalesPoint(
              date: e.key,
              revenue: e.value.rev,
              bills: e.value.bills,
            ))
        .toList();
  }

  /// Admin-only: fetches sales for a specific `YYYY-MM` month using composite index.
  Future<List<SaleRecord>> fetchSalesByMonth(String monthKey) async {
    final snap = await _db
        .collection('sales')
        .where('monthKey', isEqualTo: monthKey)
        .orderBy('createdAt', descending: true)
        .get();
    return snap.docs.map(SaleRecord.fromFirestore).toList();
  }

  static MonthlyRevenueSummary summarizeMonth(
    String monthKey,
    List<SaleRecord> sales,
  ) {
    var revenue = 0.0;
    var units = 0;
    var barcode = 0;
    var pos = 0;
    for (final s in sales) {
      revenue += s.totalAmount;
      for (final item in s.items) {
        units += item.qty;
      }
      if (s.source == 'pos_import') {
        pos++;
      } else {
        barcode++;
      }
    }
    return MonthlyRevenueSummary(
      monthKey: monthKey,
      totalRevenue: revenue,
      billCount: sales.length,
      totalUnitsSold: units,
      barcodeBills: barcode,
      posImportBills: pos,
    );
  }

  /// Admin-only: fetches recent audit logs, optionally filtered by `actionType`.
  Future<List<AuditLogEntry>> fetchAuditLogs({
    String? actionType,
    int limit = 200,
  }) async {
    Query<Map<String, dynamic>> query = _db.collection('audit_logs');
    if (actionType != null && actionType.isNotEmpty) {
      query = query.where('actionType', isEqualTo: actionType);
    }
    final snap =
        await query.orderBy('createdAt', descending: true).limit(limit).get();
    return snap.docs.map(AuditLogEntry.fromFirestore).toList();
  }

  /// Admin-only: exports full local JSON backup (Spark-compatible alternative to Blaze GCS exports).
  Future<String> buildFullJsonBackup() async {
    final results = await Future.wait([
      _db.collection('store_config').doc('public').get(),
      _db.collection('products').get(),
      _db.collection('batches').get(),
      _db.collection('sales').orderBy('createdAt', descending: true).get(),
      _db.collection('returns').orderBy('createdAt', descending: true).get(),
      _db.collection('audit_logs').orderBy('createdAt', descending: true).get(),
    ]);

    final configSnap = results[0] as DocumentSnapshot<Map<String, dynamic>>;
    final productsSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final batchesSnap = results[2] as QuerySnapshot<Map<String, dynamic>>;
    final salesSnap = results[3] as QuerySnapshot<Map<String, dynamic>>;
    final returnsSnap = results[4] as QuerySnapshot<Map<String, dynamic>>;
    final auditSnap = results[5] as QuerySnapshot<Map<String, dynamic>>;

    final config = configSnap.exists
        ? StoreConfig.fromFirestore(configSnap)
        : StoreConfig.empty();
    final products = productsSnap.docs.map(Product.fromFirestore).toList();
    final batches = batchesSnap.docs.map(InventoryBatch.fromFirestore).toList();
    final sales = salesSnap.docs.map(SaleRecord.fromFirestore).toList();
    final returns = returnsSnap.docs.map(ReturnRecord.fromFirestore).toList();
    final logs = auditSnap.docs.map(AuditLogEntry.fromFirestore).toList();

    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'storeConfig': {
        'pharmacyName': config.pharmacyName,
        'registeredName': config.registeredName,
        'address': config.address,
        'phone': config.phone,
        'email': config.email,
        'licenceHolderName': config.licenceHolderName,
        'form20Number': config.form20Number,
        'form21Number': config.form21Number,
        'pharmacist': config.pharmacist.toMap(),
        'storeMode': config.storeMode,
        'retailShowPricing': config.retailShowPricing,
        'snapshotCacheHours': config.snapshotCacheHours,
        'returnPolicyText': config.returnPolicyText,
      },
      'products': products
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'genericName': p.genericName,
                'brandName': p.brandName,
                'manufacturer': p.manufacturer,
                'category': p.category,
                'packSize': p.packSize,
                'barcodes': p.barcodes,
                'requiresPrescription': p.requiresPrescription,
                'defaultPtr': p.defaultPtr,
                'defaultPtc': p.defaultPtc,
                'totalSellableStock': p.totalSellableStock,
                'isActive': p.isActive,
              })
          .toList(),
      'batches': batches
          .map((b) => {
                'id': b.id,
                'productId': b.productId,
                'batchNumber': b.batchNumber,
                'expiryDate': b.expiryDate.toIso8601String(),
                'quantity': b.quantity,
                'purchasePrice': b.purchasePrice,
                'ptr': b.ptr,
                'ptc': b.ptc,
                'supplierName': b.supplierName,
                'status': b.status,
              })
          .toList(),
      'sales': sales.map((s) => s.toJson()).toList(),
      'returns': returns.map((r) => r.toJson()).toList(),
      'auditLogs': logs.map((l) => l.toJson()).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static String buildSalesCsv(List<SaleRecord> sales) {
    final buffer = StringBuffer();
    buffer.writeln('SaleNumber,Month,Date,Source,SoldBy,Role,ItemsCount,TotalAmount');
    for (final s in sales) {
      buffer.writeln([
        s.saleNumber,
        s.monthKey,
        s.createdAt.toIso8601String(),
        s.source,
        s.soldByName,
        s.soldByRole,
        s.items.length,
        s.totalAmount.toStringAsFixed(2),
      ].map(Formatters.csvCell).join(','));
    }
    return buffer.toString();
  }
}
