import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../core/firebase_config.dart';
import '../models/app_user.dart';

class StaffService {
  final FirebaseFirestore _db;

  StaffService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  Stream<List<AppUser>> streamUsers() {
    return _db.collection('users').snapshots().map((snap) {
      final list = snap.docs.map(AppUser.fromFirestore).toList();
      list.sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
      return list;
    });
  }

  /// Creates a Firebase Auth account using an isolated secondary FirebaseApp
  /// so the currently signed-in admin is NOT signed out (Spark-compatible, no Cloud Functions).
  Future<AppUser> createStaffUser({
    required String email,
    required String password,
    required String displayName,
    required String role,
  }) async {
    if (role != 'staff' && role != 'admin') {
      throw ArgumentError('Role must be staff or admin');
    }

    final appName = 'staff_provision_${DateTime.now().millisecondsSinceEpoch}';
    final secondaryApp = await Firebase.initializeApp(
      name: appName,
      options: FirebaseConfig.options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = cred.user?.uid;
      if (uid == null) {
        throw StateError('Failed to obtain UID for new user.');
      }
      await secondaryAuth.signOut();

      final now = DateTime.now();
      final newUser = AppUser(
        uid: uid,
        email: email.trim(),
        displayName: displayName.trim(),
        role: role,
        active: true,
        createdAt: now,
        updatedAt: now,
      );

      await _db
          .collection('users')
          .doc(uid)
          .set(newUser.toFirestore(includeServerTimestamps: true));
      return newUser;
    } finally {
      await secondaryApp.delete();
    }
  }

  Future<void> updateStaffUser({
    required AppUser user,
    required String displayName,
    required String role,
    required bool active,
  }) async {
    await _db.collection('users').doc(user.uid).update({
      'displayName': displayName.trim(),
      'role': role,
      'active': active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
