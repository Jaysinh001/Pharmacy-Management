import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/store_config.dart';

class StoreConfigService {
  final FirebaseFirestore _db;

  StoreConfigService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _docRef =>
      _db.collection('store_config').doc('public');

  Stream<StoreConfig> streamPublicConfig() {
    return _docRef.snapshots().map((snap) {
      if (!snap.exists) return StoreConfig.empty();
      return StoreConfig.fromFirestore(snap);
    });
  }

  Future<StoreConfig> fetchPublicConfig() async {
    final snap = await _docRef.get();
    if (!snap.exists) return StoreConfig.empty();
    return StoreConfig.fromFirestore(snap);
  }

  Future<void> savePublicConfig(StoreConfig config) async {
    await _docRef.set(config.toFirestore());
  }
}
