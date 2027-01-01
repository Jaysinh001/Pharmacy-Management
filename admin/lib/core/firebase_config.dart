import 'package:firebase_core/firebase_core.dart';

/// White-label Firebase Web/Mobile configuration resolved from `--dart-define`
/// or `--dart-define-from-file=config/firebase.local.json` without hardcoding
/// client Firebase IDs in source code.
class FirebaseConfig {
  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String authDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const String storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  static FirebaseOptions get options {
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      authDomain: authDomain.isNotEmpty ? authDomain : '$projectId.firebaseapp.com',
      storageBucket:
          storageBucket.isNotEmpty ? storageBucket : '$projectId.firebasestorage.app',
    );
  }
}
