import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/sale_record.dart';

class CartLineRequest {
  final Product product;
  final int quantity;
  final String? overrideBatchId;
  final double? unitPtcOverride;

  const CartLineRequest({
    required this.product,
    required this.quantity,
    this.overrideBatchId,
    this.unitPtcOverride,
  });
}

class SalesService {
  final FirebaseFirestore _db;

  SalesService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// Atomically validates non-expired batch stock, applies FEFO (or manual override),
  /// updates batch quantities + product totalSellableStock, records `sales/{saleId}`,
  /// and appends `audit_logs`.
  Future<SaleRecord> completeBarcodeSale({
    required List<CartLineRequest> cartLines,
    required AppUser actor,
    String source = 'barcode_scan',
    String? customSaleNumber,
  }) async {
    if (cartLines.isEmpty) {
      throw ArgumentError('Cart cannot be empty.');
    }

    final productBatchRefs = <String, List<DocumentReference<Map<String, dynamic>>>>{};
    for (final line in cartLines) {
      if (line.quantity <= 0) {
        throw ArgumentError('Quantity for ${line.product.name} must be positive.');
      }
      if (!productBatchRefs.containsKey(line.product.id)) {
        final snap = await _db
            .collection('batches')
            .where('productId', isEqualTo: line.product.id)
            .get();
        productBatchRefs[line.product.id] = snap.docs.map((d) => d.reference).toList();
      }
    }

    final saleRef = _db.collection('sales').doc();
    final now = DateTime.now();
    final saleNumber = (customSaleNumber != null && customSaleNumber.trim().isNotEmpty)
        ? customSaleNumber.trim()
        : 'BILL-${now.millisecondsSinceEpoch}';
    final monthKey = Formatters.monthKey(now);

    return _db.runTransaction((tx) async {
      final prodSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      final batchSnapsByProduct = <String, List<InventoryBatch>>{};

      // 1. Read all product and batch docs before any write
      for (final productId in productBatchRefs.keys) {
        final prodRef = _db.collection('products').doc(productId);
        final prodSnap = await tx.get(prodRef);
        if (!prodSnap.exists) {
          throw StateError('Product $productId no longer exists.');
        }
        prodSnaps[productId] = prodSnap;

        final batches = <InventoryBatch>[];
        for (final batchRef in productBatchRefs[productId]!) {
          final bSnap = await tx.get(batchRef);
          if (bSnap.exists) {
            batches.add(InventoryBatch.fromFirestore(bSnap));
          }
        }
        batchSnapsByProduct[productId] = batches;
      }

      // 2. Plan FEFO / override allocations across cart lines
      final workingBatches = <String, Map<String, InventoryBatch>>{};
      for (final entry in batchSnapsByProduct.entries) {
        workingBatches[entry.key] = {
          for (final b in entry.value) b.id: b,
        };
      }

      final saleItems = <SaleLineItem>[];
      final auditEntries = <Map<String, dynamic>>[];
      final touchedBatchUpdates = <String, InventoryBatch>{};
      var totalAmount = 0.0;

      for (final line in cartLines) {
        final productId = line.product.id;
        final currentList = workingBatches[productId]!.values.toList();
        final allocations = InventoryBatch.planFefoDeduction(
          batches: currentList,
          requestedQuantity: line.quantity,
          now: now,
          preferredBatchId: line.overrideBatchId,
        );

        for (final alloc in allocations) {
          final b = alloc.batch;
          final remainingQty = b.quantity - alloc.quantity;
          final updatedBatch = InventoryBatch(
            id: b.id,
            productId: b.productId,
            batchNumber: b.batchNumber,
            expiryDate: b.expiryDate,
            quantity: remainingQty,
            purchasePrice: b.purchasePrice,
            ptr: b.ptr,
            ptc: b.ptc,
            supplierName: b.supplierName,
            status: remainingQty == 0 ? 'depleted' : 'active',
            createdAt: b.createdAt,
            updatedAt: now,
          );
          workingBatches[productId]![b.id] = updatedBatch;
          touchedBatchUpdates[b.id] = updatedBatch;

          final unitPtc = line.unitPtcOverride ??
              (b.ptc > 0 ? b.ptc : line.product.defaultPtc);
          final lineTotal = double.parse((unitPtc * alloc.quantity).toStringAsFixed(2));
          totalAmount += lineTotal;

          saleItems.add(SaleLineItem(
            productId: productId,
            productName: line.product.name,
            batchId: b.id,
            batchNumber: b.batchNumber,
            qty: alloc.quantity,
            unitPtc: unitPtc,
            lineTotal: lineTotal,
          ));
        }
      }

      if (saleItems.isEmpty || saleItems.length > 500) {
        throw StateError('Sale must contain 1 to 500 batch line items.');
      }

      // 3. Apply batch & product updates + prepare audit logs
      for (final b in touchedBatchUpdates.values) {
        tx.update(_db.collection('batches').doc(b.id), {
          'quantity': b.quantity,
          'status': b.status,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      for (final productId in productBatchRefs.keys) {
        final beforeProductQty =
            (prodSnaps[productId]!.data()?['totalSellableStock'] as num?)?.toInt() ?? 0;
        final afterProductQty = workingBatches[productId]!.values
            .where((b) => b.isSellableAt(now))
            .fold<int>(0, (acc, b) => acc + b.quantity);

        tx.update(_db.collection('products').doc(productId), {
          'totalSellableStock': afterProductQty,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final productSoldItems =
            saleItems.where((item) => item.productId == productId).toList();
        final delta =
            productSoldItems.fold<int>(0, (acc, item) => acc + item.qty);

        auditEntries.add({
          'actionType': source == 'pos_import' ? 'pos_import' : 'barcode_sale',
          'actorUid': actor.uid,
          if (actor.displayName.trim().isNotEmpty)
            'actorName': actor.displayName.trim(),
          'actorRole': actor.role,
          'productId': productId,
          'batchId': productSoldItems.length == 1
              ? productSoldItems.first.batchId
              : null,
          'quantityDelta': -delta,
          'beforeQty': beforeProductQty,
          'afterQty': afterProductQty,
          'reason': 'Sale $saleNumber (${productSoldItems.map((e) => "${e.batchNumber} x${e.qty}").join(", ")})',
          'referenceId': saleRef.id,
          'source': source,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      final roundedTotal = double.parse(totalAmount.toStringAsFixed(2));
      tx.set(saleRef, {
        'saleNumber': saleNumber,
        'source': source,
        'items': saleItems.map((e) => e.toMap()).toList(),
        'totalAmount': roundedTotal,
        'soldByUid': actor.uid,
        if (actor.displayName.trim().isNotEmpty)
          'soldByName': actor.displayName.trim(),
        'soldByRole': actor.role,
        'createdAt': FieldValue.serverTimestamp(),
        'monthKey': monthKey,
      });

      for (final log in auditEntries) {
        tx.set(_db.collection('audit_logs').doc(), log);
      }

      return SaleRecord(
        id: saleRef.id,
        saleNumber: saleNumber,
        source: source,
        items: saleItems,
        totalAmount: roundedTotal,
        soldByUid: actor.uid,
        soldByName: actor.displayName,
        soldByRole: actor.role,
        createdAt: now,
        monthKey: monthKey,
      );
    });
  }
}
