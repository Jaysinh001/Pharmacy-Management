import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/store_config.dart';

class PublicSnapshotMeta {
  final int version;
  final DateTime? updatedAt;
  final int chunkCount;
  final int totalProducts;
  final String storeMode;
  final String publishedByName;

  const PublicSnapshotMeta({
    required this.version,
    required this.updatedAt,
    required this.chunkCount,
    required this.totalProducts,
    required this.storeMode,
    required this.publishedByName,
  });

  factory PublicSnapshotMeta.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return PublicSnapshotMeta(
      version: (data['version'] as num?)?.toInt() ?? 0,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
      chunkCount: (data['chunkCount'] as num?)?.toInt() ?? 0,
      totalProducts: (data['totalProducts'] as num?)?.toInt() ?? 0,
      storeMode: data['storeMode'] as String? ?? 'retail',
      publishedByName: data['publishedByName'] as String? ?? '',
    );
  }
}

class SnapshotService {
  static const int maxItemsPerChunk = 1500;
  final FirebaseFirestore _db;

  SnapshotService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  Stream<PublicSnapshotMeta?> streamSnapshotMeta() {
    return _db
        .collection('public_stock_meta')
        .doc('current')
        .snapshots()
        .map((snap) => snap.exists ? PublicSnapshotMeta.fromFirestore(snap) : null);
  }

  /// Compiles active products and non-expired active batch quantities into compact
  /// `public_stock_chunks/chunk_0..N` documents and updates `public_stock_meta/current`.
  Future<PublicSnapshotMeta> publishPublicSnapshot({
    required StoreConfig storeConfig,
    required AppUser actor,
  }) async {
    final now = DateTime.now();
    final productsSnap = await _db.collection('products').get();
    final batchesSnap = await _db
        .collection('batches')
        .where('status', isEqualTo: 'active')
        .get();

    // Recompute exact non-expired sellable stock per product directly from batches
    final sellableByProduct = <String, int>{};
    for (final bDoc in batchesSnap.docs) {
      final batch = InventoryBatch.fromFirestore(bDoc);
      if (batch.isSellableAt(now)) {
        sellableByProduct[batch.productId] =
            (sellableByProduct[batch.productId] ?? 0) + batch.quantity;
      }
    }

    final includePricing =
        storeConfig.isHospitalMode || storeConfig.retailShowPricing;

    final compactItems = <Map<String, dynamic>>[];
    for (final pDoc in productsSnap.docs) {
      final product = Product.fromFirestore(pDoc);
      if (!product.isActive) continue;
      final exactQty = sellableByProduct[product.id] ?? 0;
      final syncedProduct = Product(
        id: product.id,
        name: product.name,
        genericName: product.genericName,
        brandName: product.brandName,
        manufacturer: product.manufacturer,
        category: product.category,
        packSize: product.packSize,
        composition: product.composition,
        barcodes: product.barcodes,
        requiresPrescription: product.requiresPrescription,
        defaultPtr: product.defaultPtr,
        defaultPtc: product.defaultPtc,
        totalSellableStock: exactQty,
        isActive: product.isActive,
        searchKeywords: product.searchKeywords,
        createdAt: product.createdAt,
        updatedAt: product.updatedAt,
      );
      compactItems
          .add(syncedProduct.toCompactSnapshotItem(includePricing: includePricing));
    }

    compactItems.sort((a, b) =>
        (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase()));

    final version = now.millisecondsSinceEpoch ~/ 1000;
    final chunks = <List<Map<String, dynamic>>>[];
    for (var i = 0; i < compactItems.length; i += maxItemsPerChunk) {
      final end = (i + maxItemsPerChunk) > compactItems.length
          ? compactItems.length
          : i + maxItemsPerChunk;
      chunks.add(compactItems.sublist(i, end));
    }

    final existingChunksSnap = await _db.collection('public_stock_chunks').get();
    final batchWrite = _db.batch();

    for (var i = 0; i < chunks.length; i++) {
      final chunkRef = _db.collection('public_stock_chunks').doc('chunk_$i');
      batchWrite.set(chunkRef, {
        'items': chunks[i],
        'version': version,
        'chunkIndex': i,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    // Remove obsolete extra chunk docs if catalog shrank
    final validChunkIds = {for (var i = 0; i < chunks.length; i++) 'chunk_$i'};
    for (final oldDoc in existingChunksSnap.docs) {
      if (!validChunkIds.contains(oldDoc.id)) {
        batchWrite.delete(oldDoc.reference);
      }
    }

    final metaRef = _db.collection('public_stock_meta').doc('current');
    batchWrite.set(metaRef, {
      'version': version,
      'updatedAt': FieldValue.serverTimestamp(),
      'chunkCount': chunks.length,
      'totalProducts': compactItems.length,
      'storeMode': storeConfig.storeMode,
      'publishedByUid': actor.uid,
      if (actor.displayName.trim().isNotEmpty)
        'publishedByName': actor.displayName.trim(),
    });

    final auditRef = _db.collection('audit_logs').doc();
    batchWrite.set(auditRef, {
      'actionType': 'snapshot_publish',
      'actorUid': actor.uid,
      if (actor.displayName.trim().isNotEmpty)
        'actorName': actor.displayName.trim(),
      'actorRole': actor.role,
      'productId': null,
      'batchId': null,
      'reason':
          'Published ${compactItems.length} products across ${chunks.length} chunk(s) (${storeConfig.storeMode} mode)',
      'referenceId': 'v$version',
      'source': 'snapshot_publish',
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batchWrite.commit();

    return PublicSnapshotMeta(
      version: version,
      updatedAt: now,
      chunkCount: chunks.length,
      totalProducts: compactItems.length,
      storeMode: storeConfig.storeMode,
      publishedByName: actor.displayName,
    );
  }
}
