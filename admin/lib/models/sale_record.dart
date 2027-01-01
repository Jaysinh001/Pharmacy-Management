import 'package:cloud_firestore/cloud_firestore.dart';

class SaleLineItem {
  final String productId;
  final String productName;
  final String batchId;
  final String batchNumber;
  final int qty;
  final double unitPtc;
  final double lineTotal;

  const SaleLineItem({
    required this.productId,
    required this.productName,
    required this.batchId,
    required this.batchNumber,
    required this.qty,
    required this.unitPtc,
    required this.lineTotal,
  });

  factory SaleLineItem.fromMap(Map<String, dynamic> data) {
    return SaleLineItem(
      productId: data['productId'] as String? ?? '',
      productName: data['productName'] as String? ?? '',
      batchId: data['batchId'] as String? ?? '',
      batchNumber: data['batchNumber'] as String? ?? '',
      qty: (data['qty'] as num?)?.toInt() ?? 0,
      unitPtc: (data['unitPtc'] as num?)?.toDouble() ?? 0.0,
      lineTotal: (data['lineTotal'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'productName': productName,
        'batchId': batchId,
        'batchNumber': batchNumber,
        'qty': qty,
        'unitPtc': unitPtc,
        'lineTotal': lineTotal,
      };
}

class SaleRecord {
  final String id;
  final String saleNumber;
  final String source; // 'barcode_scan' | 'pos_import'
  final List<SaleLineItem> items;
  final double totalAmount;
  final String soldByUid;
  final String soldByName;
  final String soldByRole;
  final DateTime createdAt;
  final String monthKey;

  const SaleRecord({
    required this.id,
    required this.saleNumber,
    required this.source,
    required this.items,
    required this.totalAmount,
    required this.soldByUid,
    required this.soldByName,
    required this.soldByRole,
    required this.createdAt,
    required this.monthKey,
  });

  factory SaleRecord.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    final rawItems = data['items'] as List? ?? const [];
    return SaleRecord(
      id: doc.id,
      saleNumber: data['saleNumber'] as String? ?? '',
      source: data['source'] as String? ?? 'barcode_scan',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(SaleLineItem.fromMap)
          .toList(),
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      soldByUid: data['soldByUid'] as String? ?? '',
      soldByName: data['soldByName'] as String? ?? '',
      soldByRole: data['soldByRole'] as String? ?? 'staff',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      monthKey: data['monthKey'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'saleNumber': saleNumber,
        'source': source,
        'items': items.map((e) => e.toMap()).toList(),
        'totalAmount': totalAmount,
        'soldByUid': soldByUid,
        'soldByName': soldByName,
        'soldByRole': soldByRole,
        'createdAt': createdAt.toIso8601String(),
        'monthKey': monthKey,
      };
}
