import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/return_record.dart';

class ReturnsService {
  final FirebaseFirestore _db;

  ReturnsService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  Stream<List<ReturnRecord>> streamRecentReturns({int limit = 100}) {
    return _db
        .collection('returns')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(ReturnRecord.fromFirestore).toList());
  }

  /// Processes a customer or supplier return inside an atomic Firestore transaction.
  /// - customer_return with restock=true: adds qty back to non-expired batch & updates product totalSellableStock.
  /// - customer_return with restock=false: logs return without adding damaged/opened units back to sellable stock.
  /// - supplier_return: deducts qty from batch, sets status='returned' when depleted, updates totalSellableStock.
  Future<void> processReturn({
    required String returnType, // 'customer_return' | 'supplier_return'
    required InventoryBatch batch,
    required int qty,
    required bool restock,
    required String reason,
    required double refundOrCreditAmount,
    required AppUser actor,
  }) async {
    if (qty <= 0) {
      throw ArgumentError('Return quantity must be positive.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('Return reason is required.');
    }
    if (returnType != 'customer_return' && returnType != 'supplier_return') {
      throw ArgumentError('Invalid return type: $returnType');
    }

    final existingBatchesSnap = await _db
        .collection('batches')
        .where('productId', isEqualTo: batch.productId)
        .get();
    final productRef = _db.collection('products').doc(batch.productId);
    final targetBatchRef = _db.collection('batches').doc(batch.id);
    final returnRef = _db.collection('returns').doc();
    final auditRef = _db.collection('audit_logs').doc();

    await _db.runTransaction((tx) async {
      final prodSnap = await tx.get(productRef);
      if (!prodSnap.exists) {
        throw StateError('Product ${batch.productId} not found.');
      }

      final batchSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final doc in existingBatchesSnap.docs) {
        batchSnaps.add(await tx.get(doc.reference));
      }

      final targetSnap = await tx.get(targetBatchRef);
      if (!targetSnap.exists) {
        throw StateError('Batch ${batch.batchNumber} not found.');
      }
      final currentBatch = InventoryBatch.fromFirestore(targetSnap);
      final now = DateTime.now();
      final beforeProductQty =
          (prodSnap.data()?['totalSellableStock'] as num?)?.toInt() ?? 0;

      var nextBatchQty = currentBatch.quantity;
      var nextStatus = currentBatch.status;
      var effectiveRestocked = false;
      var quantityDelta = 0;

      if (returnType == 'customer_return') {
        if (restock) {
          if (currentBatch.isExpiredAt(now)) {
            throw StateError('Cannot restock an expired batch.');
          }
          nextBatchQty = currentBatch.quantity + qty;
          nextStatus = 'active';
          effectiveRestocked = true;
          quantityDelta = qty;
        } else {
          effectiveRestocked = false;
          quantityDelta = 0;
        }
      } else {
        // supplier_return
        if (currentBatch.quantity < qty) {
          throw StateError(
            'Cannot return $qty units to supplier; batch only has ${currentBatch.quantity} units.',
          );
        }
        nextBatchQty = currentBatch.quantity - qty;
        nextStatus = nextBatchQty == 0 ? 'returned' : currentBatch.status;
        effectiveRestocked = false;
        quantityDelta = -qty;
      }

      var afterProductQty = 0;
      for (final snap in batchSnaps) {
        if (!snap.exists) continue;
        if (snap.id == batch.id) {
          if (nextStatus == 'active' &&
              nextBatchQty > 0 &&
              !currentBatch.isExpiredAt(now)) {
            afterProductQty += nextBatchQty;
          }
        } else {
          final other = InventoryBatch.fromFirestore(snap);
          if (other.isSellableAt(now)) {
            afterProductQty += other.quantity;
          }
        }
      }

      if (nextBatchQty != currentBatch.quantity ||
          nextStatus != currentBatch.status) {
        tx.update(targetBatchRef, {
          'quantity': nextBatchQty,
          'status': nextStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.update(productRef, {
          'totalSellableStock': afterProductQty,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      tx.set(returnRef, {
        'returnType': returnType,
        'productId': batch.productId,
        'batchId': batch.id,
        'batchNumber': currentBatch.batchNumber,
        'qty': qty,
        'restocked': effectiveRestocked,
        'reason': reason.trim(),
        'refundOrCreditAmount': refundOrCreditAmount,
        'processedByUid': actor.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.set(auditRef, {
        'actionType': returnType,
        'actorUid': actor.uid,
        if (actor.displayName.trim().isNotEmpty)
          'actorName': actor.displayName.trim(),
        'actorRole': actor.role,
        'productId': batch.productId,
        'batchId': batch.id,
        'quantityDelta': quantityDelta,
        'beforeQty': beforeProductQty,
        'afterQty': afterProductQty,
        'reason': reason.trim(),
        'referenceId': returnRef.id,
        'source': 'return',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
