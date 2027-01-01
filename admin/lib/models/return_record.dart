import 'package:cloud_firestore/cloud_firestore.dart';

class ReturnRecord {
  final String id;
  final String returnType; // 'customer_return' | 'supplier_return'
  final String productId;
  final String batchId;
  final String batchNumber;
  final int qty;
  final bool restocked;
  final String reason;
  final double refundOrCreditAmount;
  final String processedByUid;
  final DateTime createdAt;

  const ReturnRecord({
    required this.id,
    required this.returnType,
    required this.productId,
    required this.batchId,
    required this.batchNumber,
    required this.qty,
    required this.restocked,
    required this.reason,
    required this.refundOrCreditAmount,
    required this.processedByUid,
    required this.createdAt,
  });

  factory ReturnRecord.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return ReturnRecord(
      id: doc.id,
      returnType: data['returnType'] as String? ?? 'customer_return',
      productId: data['productId'] as String? ?? '',
      batchId: data['batchId'] as String? ?? '',
      batchNumber: data['batchNumber'] as String? ?? '',
      qty: (data['qty'] as num?)?.toInt() ?? 0,
      restocked: data['restocked'] as bool? ?? false,
      reason: data['reason'] as String? ?? '',
      refundOrCreditAmount:
          (data['refundOrCreditAmount'] as num?)?.toDouble() ?? 0.0,
      processedByUid: data['processedByUid'] as String? ?? '',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'returnType': returnType,
        'productId': productId,
        'batchId': batchId,
        'batchNumber': batchNumber,
        'qty': qty,
        'restocked': restocked,
        'reason': reason,
        'refundOrCreditAmount': refundOrCreditAmount,
        'processedByUid': processedByUid,
        'createdAt': createdAt.toIso8601String(),
      };
}
