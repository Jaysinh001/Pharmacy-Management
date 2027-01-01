import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';

class InventoryService {
  final FirebaseFirestore _db;

  InventoryService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _productsRef =>
      _db.collection('products');
  CollectionReference<Map<String, dynamic>> get _batchesRef =>
      _db.collection('batches');
  CollectionReference<Map<String, dynamic>> get _auditRef =>
      _db.collection('audit_logs');

  Stream<List<Product>> streamProducts() {
    return _productsRef.snapshots().map((snap) {
      final list = snap.docs.map(Product.fromFirestore).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  Stream<List<InventoryBatch>> streamAllBatches() {
    return _batchesRef.snapshots().map((snap) {
      final list = snap.docs.map(InventoryBatch.fromFirestore).toList();
      list.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
      return list;
    });
  }

  Future<List<InventoryBatch>> fetchProductBatches(String productId) async {
    final snap = await _batchesRef
        .where('productId', isEqualTo: productId)
        .get();
    final list = snap.docs.map(InventoryBatch.fromFirestore).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    return list;
  }

  Future<String> saveProduct({
    required Product product,
    required bool isCreate,
  }) async {
    if (isCreate) {
      final docRef = _productsRef.doc();
      await docRef.set(product.toFirestore(isCreate: true));
      return docRef.id;
    } else {
      await _productsRef.doc(product.id).update(product.toFirestore(isCreate: false));
      return product.id;
    }
  }

  Future<void> deleteProduct(String productId) async {
    await _productsRef.doc(productId).delete();
  }

  /// Atomically adds a new batch, recomputes product.totalSellableStock from
  /// non-expired active batches, and appends an immutable audit_logs entry.
  Future<void> addBatch({
    required InventoryBatch batch,
    required AppUser actor,
    String reason = 'New batch added',
  }) async {
    final existingBatchesSnap = await _batchesRef
        .where('productId', isEqualTo: batch.productId)
        .get();
    final productRef = _productsRef.doc(batch.productId);
    final newBatchRef = _batchesRef.doc();
    final auditRef = _auditRef.doc();

    await _db.runTransaction((tx) async {
      final prodSnap = await tx.get(productRef);
      if (!prodSnap.exists) {
        throw StateError('Product ${batch.productId} not found.');
      }

      final batchSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final doc in existingBatchesSnap.docs) {
        batchSnaps.add(await tx.get(doc.reference));
      }

      final now = DateTime.now();
      final beforeQty = (prodSnap.data()?['totalSellableStock'] as num?)?.toInt() ?? 0;

      var sellableSum = 0;
      for (final snap in batchSnaps) {
        if (!snap.exists) continue;
        final b = InventoryBatch.fromFirestore(snap);
        if (b.isSellableAt(now)) {
          sellableSum += b.quantity;
        }
      }

      final effectiveStatus =
          batch.isExpiredAt(now) ? 'expired' : (batch.quantity <= 0 ? 'depleted' : 'active');
      final batchToWrite = InventoryBatch(
        id: newBatchRef.id,
        productId: batch.productId,
        batchNumber: batch.batchNumber,
        expiryDate: batch.expiryDate,
        quantity: batch.quantity,
        purchasePrice: batch.purchasePrice,
        ptr: batch.ptr,
        ptc: batch.ptc,
        supplierName: batch.supplierName,
        status: effectiveStatus,
        createdAt: now,
        updatedAt: now,
      );

      if (batchToWrite.isSellableAt(now)) {
        sellableSum += batchToWrite.quantity;
      }

      tx.set(newBatchRef, batchToWrite.toFirestore(isCreate: true));
      tx.update(productRef, {
        'totalSellableStock': sellableSum,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(auditRef, {
        'actionType': 'stock_add',
        'actorUid': actor.uid,
        if (actor.displayName.trim().isNotEmpty) 'actorName': actor.displayName.trim(),
        'actorRole': actor.role,
        'productId': batch.productId,
        'batchId': newBatchRef.id,
        'quantityDelta': batch.quantity,
        'beforeQty': beforeQty,
        'afterQty': sellableSum,
        'reason': reason.trim().isEmpty ? 'Batch ${batch.batchNumber} added' : reason.trim(),
        'referenceId': newBatchRef.id,
        'source': 'manual',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Atomically adjusts a batch quantity (or writes off an expired batch)
  /// and appends an immutable audit_logs entry.
  Future<void> adjustOrWriteOffBatch({
    required InventoryBatch batch,
    required int newQuantity,
    required bool markExpiredWriteOff,
    required String reason,
    required AppUser actor,
  }) async {
    if (newQuantity < 0) {
      throw ArgumentError('Quantity cannot be negative.');
    }

    final existingBatchesSnap = await _batchesRef
        .where('productId', isEqualTo: batch.productId)
        .get();
    final productRef = _productsRef.doc(batch.productId);
    final targetBatchRef = _batchesRef.doc(batch.id);
    final auditRef = _auditRef.doc();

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
        throw StateError('Batch ${batch.batchNumber} no longer exists.');
      }
      final currentBatch = InventoryBatch.fromFirestore(targetSnap);
      final now = DateTime.now();
      final beforeProductQty =
          (prodSnap.data()?['totalSellableStock'] as num?)?.toInt() ?? 0;

      final nextQty = markExpiredWriteOff ? 0 : newQuantity;
      final nextStatus = markExpiredWriteOff
          ? 'expired'
          : (currentBatch.isExpiredAt(now)
              ? 'expired'
              : (nextQty == 0 ? 'depleted' : 'active'));

      var sellableSum = 0;
      for (final snap in batchSnaps) {
        if (!snap.exists) continue;
        if (snap.id == batch.id) {
          if (nextStatus == 'active' && nextQty > 0 && !currentBatch.isExpiredAt(now)) {
            sellableSum += nextQty;
          }
        } else {
          final other = InventoryBatch.fromFirestore(snap);
          if (other.isSellableAt(now)) {
            sellableSum += other.quantity;
          }
        }
      }

      tx.update(targetBatchRef, {
        'quantity': nextQty,
        'status': nextStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(productRef, {
        'totalSellableStock': sellableSum,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(auditRef, {
        'actionType': markExpiredWriteOff ? 'expiry_writeoff' : 'manual_adjustment',
        'actorUid': actor.uid,
        if (actor.displayName.trim().isNotEmpty) 'actorName': actor.displayName.trim(),
        'actorRole': actor.role,
        'productId': batch.productId,
        'batchId': batch.id,
        'quantityDelta': nextQty - currentBatch.quantity,
        'beforeQty': beforeProductQty,
        'afterQty': sellableSum,
        'reason': reason.trim(),
        'referenceId': batch.id,
        'source': markExpiredWriteOff ? 'expiry_writeoff' : 'manual',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
