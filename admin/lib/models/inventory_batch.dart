import 'package:cloud_firestore/cloud_firestore.dart';

enum ExpiryBucket { expired, days30, days60, days90, safe }

class BatchAllocation {
  final InventoryBatch batch;
  final int quantity;

  const BatchAllocation({required this.batch, required this.quantity});
}

class InventoryBatch {
  final String id;
  final String productId;
  final String batchNumber;
  final DateTime expiryDate;
  final int quantity;
  final double purchasePrice;
  final double ptr;
  final double ptc;
  final String supplierName;
  final String status; // 'active' | 'depleted' | 'expired' | 'returned'
  final DateTime createdAt;
  final DateTime updatedAt;

  const InventoryBatch({
    required this.id,
    required this.productId,
    required this.batchNumber,
    required this.expiryDate,
    required this.quantity,
    required this.purchasePrice,
    required this.ptr,
    required this.ptc,
    required this.supplierName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  bool isExpiredAt(DateTime reference) {
    final today = DateTime(reference.year, reference.month, reference.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return !exp.isAfter(today);
  }

  bool isSellableAt(DateTime reference) =>
      status == 'active' && quantity > 0 && !isExpiredAt(reference);

  ExpiryBucket expiryBucketAt(DateTime reference) {
    final today = DateTime(reference.year, reference.month, reference.day);
    final exp = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    final diffDays = exp.difference(today).inDays;
    if (diffDays <= 0) return ExpiryBucket.expired;
    if (diffDays <= 30) return ExpiryBucket.days30;
    if (diffDays <= 60) return ExpiryBucket.days60;
    if (diffDays <= 90) return ExpiryBucket.days90;
    return ExpiryBucket.safe;
  }

  factory InventoryBatch.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return InventoryBatch(
      id: doc.id,
      productId: data['productId'] as String? ?? '',
      batchNumber: data['batchNumber'] as String? ?? '',
      expiryDate: data['expiryDate'] is Timestamp
          ? (data['expiryDate'] as Timestamp).toDate()
          : DateTime.now(),
      quantity: (data['quantity'] as num?)?.toInt() ?? 0,
      purchasePrice: (data['purchasePrice'] as num?)?.toDouble() ?? 0.0,
      ptr: (data['ptr'] as num?)?.toDouble() ?? 0.0,
      ptc: (data['ptc'] as num?)?.toDouble() ?? 0.0,
      supplierName: data['supplierName'] as String? ?? '',
      status: data['status'] as String? ?? 'active',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final map = <String, dynamic>{
      'batchNumber': batchNumber.trim(),
      'expiryDate': Timestamp.fromDate(expiryDate),
      'quantity': quantity,
      'purchasePrice': purchasePrice,
      'ptr': ptr,
      'ptc': ptc,
      'supplierName': supplierName.trim(),
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (isCreate) {
      map['productId'] = productId;
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    return map;
  }

  /// Pure FEFO (First-Expired, First-Out) batch selection planner.
  /// Only selects non-expired active batches with quantity > 0.
  /// If [preferredBatchId] is provided, consumes that batch first (manual override),
  /// then falls back to earliest-expiring non-expired batches for any remainder.
  static List<BatchAllocation> planFefoDeduction({
    required List<InventoryBatch> batches,
    required int requestedQuantity,
    DateTime? now,
    String? preferredBatchId,
  }) {
    if (requestedQuantity <= 0) {
      throw ArgumentError('Requested quantity must be positive');
    }
    final refNow = now ?? DateTime.now();
    final sellable = batches.where((b) => b.isSellableAt(refNow)).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));

    if (preferredBatchId != null && preferredBatchId.isNotEmpty) {
      final preferredIdx = sellable.indexWhere((b) => b.id == preferredBatchId);
      if (preferredIdx == -1) {
        throw StateError('Selected override batch is not sellable or expired');
      }
      final preferred = sellable.removeAt(preferredIdx);
      sellable.insert(0, preferred);
    }

    var remaining = requestedQuantity;
    final allocations = <BatchAllocation>[];
    for (final batch in sellable) {
      if (remaining <= 0) break;
      final take = batch.quantity >= remaining ? remaining : batch.quantity;
      allocations.add(BatchAllocation(batch: batch, quantity: take));
      remaining -= take;
    }

    if (remaining > 0) {
      final available = sellable.fold<int>(0, (acc, b) => acc + b.quantity);
      throw StateError(
        'Insufficient non-expired stock (requested $requestedQuantity, available $available)',
      );
    }
    return allocations;
  }
}
