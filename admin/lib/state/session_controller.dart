import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/store_config.dart';
import '../services/auth_service.dart';
import '../services/store_config_service.dart';

class SessionController extends ChangeNotifier {
  final AuthService _authService;
  final StoreConfigService _configService;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<StoreConfig>? _configSub;

  AppUser? currentUser;
  StoreConfig storeConfig = StoreConfig.empty();
  bool initializing = true;
  bool busy = false;
  String? errorMessage;

  SessionController({
    AuthService? authService,
    StoreConfigService? configService,
  })  : _authService = authService ?? AuthService(),
        _configService = configService ?? StoreConfigService();

  bool get isSignedIn => currentUser != null;
  bool get isAdmin => currentUser?.isAdmin ?? false;
  bool get isStaff => currentUser?.isStaff ?? false;

  void start() {
    _authSub?.cancel();
    _authSub = _authService.authStateChanges.listen((firebaseUser) async {
      if (firebaseUser == null) {
        currentUser = null;
        await _configSub?.cancel();
        _configSub = null;
        initializing = false;
        notifyListeners();
        return;
      }

      try {
        currentUser = await _authService.fetchAndVerifyProfile(firebaseUser.uid);
        errorMessage = null;
        _subscribeConfig();
      } catch (e) {
        currentUser = null;
        errorMessage = e.toString();
      } finally {
        initializing = false;
        notifyListeners();
      }
    });
  }

  void _subscribeConfig() {
    _configSub?.cancel();
    _configSub = _configService.streamPublicConfig().listen(
      (cfg) {
        storeConfig = cfg;
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  Future<void> signIn(String email, String password) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      currentUser = await _authService.signIn(email: email, password: password);
      _subscribeConfig();
    } catch (e) {
      errorMessage = e.toString().replaceFirst('Bad state: ', '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    currentUser = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _configSub?.cancel();
    super.dispose();
  }
}
