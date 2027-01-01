import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../services/inventory_service.dart';
import '../services/reports_service.dart';
import '../services/returns_service.dart';
import '../services/snapshot_service.dart';

/// Shared live cache of operational Firestore streams across the Admin Panel.
/// Prevents re-subscribing, loading-skeleton flashes, and duplicate reads when
/// navigating between screens.
class AdminDataStore extends ChangeNotifier {
  final InventoryService _inventoryService;
  final SnapshotService _snapshotService;
  final ReturnsService _returnsService;
  final ReportsService _reportsService;

  StreamSubscription<List<Product>>? _prodSub;
  StreamSubscription<List<InventoryBatch>>? _batchSub;
  StreamSubscription<PublicSnapshotMeta?>? _metaSub;
  StreamSubscription<List<ReturnRecord>>? _retSub;
  StreamSubscription<List<SaleRecord>>? _salesSub;

  List<Product> products = const [];
  List<InventoryBatch> batches = const [];
  PublicSnapshotMeta? snapshotMeta;
  List<ReturnRecord> recentReturns = const [];
  List<SaleRecord> recentSales = const [];

  bool productsReady = false;
  bool batchesReady = false;
  bool returnsReady = false;
  String? productsError;

  Map<String, Product> _productById = const {};
  Map<String, Product> get productById => _productById;

  AdminDataStore({
    InventoryService? inventoryService,
    SnapshotService? snapshotService,
    ReturnsService? returnsService,
    ReportsService? reportsService,
  })  : _inventoryService = inventoryService ?? InventoryService(),
        _snapshotService = snapshotService ?? SnapshotService(),
        _returnsService = returnsService ?? ReturnsService(),
        _reportsService = reportsService ?? ReportsService();

  void start({required bool isAdmin}) {
    _prodSub?.cancel();
    _prodSub = _inventoryService.streamProducts().listen(
      (list) {
        products = list;
        _productById = {for (final p in list) p.id: p};
        productsReady = true;
        productsError = null;
        notifyListeners();
      },
      onError: (Object err) {
        productsError = err.toString();
        productsReady = true;
        notifyListeners();
      },
    );

    _batchSub?.cancel();
    _batchSub = _inventoryService.streamAllBatches().listen(
      (list) {
        batches = list;
        batchesReady = true;
        notifyListeners();
      },
      onError: (_) {
        batchesReady = true;
        notifyListeners();
      },
    );

    _metaSub?.cancel();
    _metaSub = _snapshotService.streamSnapshotMeta().listen(
      (meta) {
        snapshotMeta = meta;
        notifyListeners();
      },
      onError: (_) {},
    );

    _retSub?.cancel();
    _retSub = _returnsService.streamRecentReturns().listen(
      (list) {
        recentReturns = list;
        returnsReady = true;
        notifyListeners();
      },
      onError: (_) {
        returnsReady = true;
        notifyListeners();
      },
    );

    _salesSub?.cancel();
    if (isAdmin) {
      _salesSub = _reportsService.streamRecentSales(days: 7).listen(
        (list) {
          recentSales = list;
          notifyListeners();
        },
        onError: (_) {},
      );
    } else {
      recentSales = const [];
    }
  }

  int computeAlertCount(DateTime now) {
    var count = 0;
    for (final b in batches) {
      if (b.status == 'active' && b.quantity > 0) {
        final bucket = b.expiryBucketAt(now);
        if (bucket == ExpiryBucket.expired || bucket == ExpiryBucket.days30) {
          count++;
        }
      }
    }
    for (final p in products) {
      if (p.isActive && p.totalSellableStock <= 0) {
        count++;
      }
    }
    return count;
  }

  @override
  void dispose() {
    _prodSub?.cancel();
    _batchSub?.cancel();
    _metaSub?.cancel();
    _retSub?.cancel();
    _salesSub?.cancel();
    super.dispose();
  }
}
