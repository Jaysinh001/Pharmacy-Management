import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? db})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentFirebaseUser => _auth.currentUser;

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user?.uid;
    if (uid == null) {
      throw StateError('Authentication failed without a user ID.');
    }
    return fetchAndVerifyProfile(uid);
  }

  Future<AppUser> fetchAndVerifyProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) {
      await _auth.signOut();
      throw StateError(
        'No staff/admin profile found in users/$uid. Ask an administrator to provision your role.',
      );
    }
    final user = AppUser.fromFirestore(doc);
    if (!user.active) {
      await _auth.signOut();
      throw StateError('Your account is currently deactivated. Contact an administrator.');
    }
    if (user.role != 'staff' && user.role != 'admin') {
      await _auth.signOut();
      throw StateError('Unauthorized role "${user.role}".');
    }
    return user;
  }

  Future<void> signOut() => _auth.signOut();
}
