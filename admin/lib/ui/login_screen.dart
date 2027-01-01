import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/firebase_config.dart';
import '../state/session_controller.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class LoginScreen extends StatefulWidget {
  final SessionController session;

  const LoginScreen({super.key, required this.session});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _shakeCtrl = SoftShakeController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Future<bool> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _shakeCtrl.shake();
      return false;
    }
    try {
      await widget.session.signIn(_emailCtrl.text, _passwordCtrl.text);
      return true;
    } catch (_) {
      _shakeCtrl.shake();
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.pharmacyColors;
    final errorText = widget.session.errorMessage;
    final isWide = MediaQuery.sizeOf(context).width >= 880;

    final formCard = SoftShake(
      controller: _shakeCtrl,
      child: GrowingCard(
        padding: const EdgeInsets.all(32),
        borderRadius: 22,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.local_pharmacy_rounded,
                      size: 26,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrawnUnderline(
                          child: Text(
                            'Staff & Admin Sign-In',
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Authorized Pharmacy Operations Portal',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!FirebaseConfig.isConfigured) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Firebase config missing. Build/run with --dart-define-from-file=config/firebase.local.json.',
                    style: TextStyle(color: tokens.danger, fontSize: 13),
                  ),
                ),
              ],
              if (errorText != null && errorText.isNotEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: tokens.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, size: 18, color: tokens.danger),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorText,
                          style: TextStyle(
                            color: tokens.danger,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Work Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || !v.contains('@')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Password is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              TickActionButton(
                label: 'Sign In to Workspace',
                loadingLabel: 'Verifying Role…',
                successLabel: 'Signed In',
                icon: Icons.login_rounded,
                onPressed: widget.session.busy ? null : _submit,
              ),
              const SizedBox(height: 14),
              Text(
                'Access is role-gated via Firestore Security Rules (Staff & Admin only).',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: CurtainReveal(
        child: isWide
            ? Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: GreyShapesBackdrop(
                        borderRadius: 24,
                        child: LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                            padding: const EdgeInsets.all(36),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (constraints.maxHeight - 72)
                                    .clamp(0.0, double.infinity),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const StatusPill(
                                    label: 'Pharmacy Management Platform',
                                    tone: StatusTone.info,
                                    icon: Icons.verified_outlined,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 24),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        DrawnUnderline(
                                          thickness: 3,
                                          child: Text(
                                            'Clinical Inventory,\nFEFO Billing &\nCompliance.',
                                            style: theme
                                                .textTheme.headlineMedium
                                                ?.copyWith(
                                              fontSize: 34,
                                              height: 1.15,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'Manage batches, barcode sales, POS imports, public stock snapshots, and UP FSDA/OC/2026-27/3208 disclosures from one unified workspace.',
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: tokens.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      StatusPill(
                                        label: 'FEFO Batch Deduction',
                                        tone: StatusTone.success,
                                        icon: Icons.check_circle_outline,
                                      ),
                                      StatusPill(
                                        label: 'Immutable Audit Trail',
                                        tone: StatusTone.neutral,
                                        icon: Icons.history,
                                      ),
                                      StatusPill(
                                        label: 'Counter QR Signage',
                                        tone: StatusTone.info,
                                        icon: Icons.qr_code_2,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: formCard,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: formCard,
                  ),
                ),
              ),
      ),
    );
  }
}
