import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'core/firebase_config.dart';
import 'state/session_controller.dart';
import 'ui/admin_shell.dart';
import 'ui/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  if (FirebaseConfig.isConfigured) {
    try {
      await Firebase.initializeApp(options: FirebaseConfig.options);
    } catch (e) {
      initError = e.toString();
    }
  }

  runApp(PharmacyAdminApp(initError: initError));
}

class PharmacyAdminApp extends StatefulWidget {
  final String? initError;

  const PharmacyAdminApp({super.key, this.initError});

  @override
  State<PharmacyAdminApp> createState() => _PharmacyAdminAppState();
}

class _PharmacyAdminAppState extends State<PharmacyAdminApp> {
  SessionController? _session;

  @override
  void initState() {
    super.initState();
    if (FirebaseConfig.isConfigured && widget.initError == null) {
      _session = SessionController()..start();
    }
  }

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!FirebaseConfig.isConfigured || widget.initError != null) {
      return MaterialApp(
        title: 'Pharmacy Admin Panel',
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.settings_suggest_outlined, size: 48),
                        const SizedBox(height: 12),
                        const Text(
                          'Firebase Configuration Required',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.initError ??
                              'Run or build with --dart-define-from-file=config/firebase.local.json (copied from config/firebase.example.json).',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final session = _session!;
    return AnimatedBuilder(
      animation: session,
      builder: (context, _) {
        return MaterialApp(
          title: session.storeConfig.pharmacyName.isNotEmpty
              ? '${session.storeConfig.pharmacyName} Admin'
              : 'Pharmacy Admin Panel',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(
            primaryHex: session.storeConfig.theme.primaryColor,
            accentHex: session.storeConfig.theme.accentColor,
          ),
          home: session.initializing
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                )
              : (session.isSignedIn
                  ? AdminShell(session: session)
                  : LoginScreen(session: session)),
        );
      },
    );
  }
}
