import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_user.dart';
import '../services/staff_service.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class StaffManagementScreen extends StatefulWidget {
  final AppUser currentUser;

  const StaffManagementScreen({super.key, required this.currentUser});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  final _staffService = StaffService();
  String _query = '';

  Future<void> _openCreateDialog() async {
    final formKey = GlobalKey<FormState>();
    final shakeCtrl = SoftShakeController();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    String role = 'staff';
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: const DrawnUnderline(
            child: Text('Create Staff / Admin Account'),
          ),
          content: SoftShake(
            controller: shakeCtrl,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SizedBox(
                width: double.maxFinite,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              error!,
                              style: TextStyle(
                                  color: Theme.of(ctx).colorScheme.error),
                            ),
                          ),
                        TextFormField(
                          controller: nameCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Full Name *'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Name required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration:
                              const InputDecoration(labelText: 'Email *'),
                          validator: (v) => v == null || !v.contains('@')
                              ? 'Valid email required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: pwdCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Temporary Password (min 6 chars) *'),
                          validator: (v) => v == null || v.length < 6
                              ? 'Minimum 6 characters'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: role,
                          decoration: const InputDecoration(labelText: 'Role'),
                          items: const [
                            DropdownMenuItem(
                                value: 'staff', child: Text('Staff')),
                            DropdownMenuItem(
                                value: 'admin', child: Text('Admin')),
                          ],
                          onChanged: (v) {
                            if (v != null) setInner(() => role = v);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TickActionButton(
              label: 'Create Account',
              loadingLabel: 'Creating…',
              successLabel: 'Created',
              icon: Icons.person_add_outlined,
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) {
                  shakeCtrl.shake();
                  return false;
                }
                try {
                  await _staffService.createStaffUser(
                    email: emailCtrl.text,
                    password: pwdCtrl.text,
                    displayName: nameCtrl.text,
                    role: role,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  return true;
                } catch (e) {
                  setInner(() => error = e.toString());
                  shakeCtrl.shake();
                  return false;
                }
              },
            ),
          ],
        ),
      ),
    );
    shakeCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;

    return StreamBuilder<List<AppUser>>(
      stream: _staffService.streamUsers(),
      builder: (context, snap) {
        final users = (snap.data ?? const <AppUser>[]).where((u) {
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          return u.displayName.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              u.role.toLowerCase().contains(q);
        }).toList();

        return ShrinkingHeadlineScaffold(
          title: 'Staff & Roles',
          subtitle:
              'Manage 2-role access (Staff & Admin) enforced in Cloud Firestore Security Rules',
          actions: [
            FilledButton.icon(
              onPressed: _openCreateDialog,
              icon: const Icon(Icons.person_add_outlined, size: 18),
              label: const Text('Add Staff / Admin'),
            ),
          ],
          body: !snap.hasData
              ? const GreyShapesSkeleton(rows: 4)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GrowingCard(
                      padding: const EdgeInsets.all(14),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Search staff by name, email or role',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < users.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Builder(builder: (context) {
                          final u = users[i];
                          final isSelf = u.uid == widget.currentUser.uid;
                          return GrowingCard(
                            animateEntrance: false,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 14),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final avatarAndInfo = Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: u.isAdmin
                                          ? tokens.infoSoft
                                          : tokens.successSoft,
                                      child: Text(
                                        (u.displayName.isNotEmpty
                                                ? u.displayName[0]
                                                : u.email[0])
                                            .toUpperCase(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: u.isAdmin
                                              ? tokens.info
                                              : tokens.success,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                '${u.displayName}${isSelf ? " (You)" : ""}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14.5),
                                              ),
                                              StatusPill(
                                                label: u.active
                                                    ? 'Active'
                                                    : 'Disabled',
                                                tone: u.active
                                                    ? StatusTone.success
                                                    : StatusTone.neutral,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${u.email} • UID: ${u.uid}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: tokens.inkSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );

                                final roleControls = Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    DropdownButton<String>(
                                      value: u.role,
                                      onChanged: isSelf
                                          ? null
                                          : (v) {
                                              if (v != null) {
                                                _staffService.updateStaffUser(
                                                  user: u,
                                                  displayName: u.displayName,
                                                  role: v,
                                                  active: u.active,
                                                );
                                              }
                                            },
                                      items: const [
                                        DropdownMenuItem(
                                            value: 'staff',
                                            child: Text('staff')),
                                        DropdownMenuItem(
                                            value: 'admin',
                                            child: Text('admin')),
                                      ],
                                    ),
                                    const SizedBox(width: 8),
                                    Switch(
                                      value: u.active,
                                      onChanged: isSelf
                                          ? null
                                          : (val) =>
                                              _staffService.updateStaffUser(
                                                user: u,
                                                displayName: u.displayName,
                                                role: u.role,
                                                active: val,
                                              ),
                                    ),
                                  ],
                                );

                                if (constraints.maxWidth < 580) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      avatarAndInfo,
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: roleControls,
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(child: avatarAndInfo),
                                    const SizedBox(width: 12),
                                    roleControls,
                                  ],
                                );
                              },
                            ),
                          );
                        }),
                      ),
                    const SizedBox(height: 12),
                    GrowingCard(
                      staggerIndex: users.length,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DrawnUnderline(
                            child: Text(
                              'Role Permissions Matrix',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const _PermissionRow(
                            capability: 'Barcode POS billing & FEFO deduction',
                            adminAllowed: true,
                            staffAllowed: true,
                          ),
                          const _PermissionRow(
                            capability: 'Manage products, batches & expiry',
                            adminAllowed: true,
                            staffAllowed: true,
                          ),
                          const _PermissionRow(
                            capability: 'Process customer & supplier returns',
                            adminAllowed: true,
                            staffAllowed: true,
                          ),
                          const _PermissionRow(
                            capability: 'CSV / Excel import & snapshot publish',
                            adminAllowed: true,
                            staffAllowed: true,
                          ),
                          const _PermissionRow(
                            capability: 'View revenue, sales history & audit logs',
                            adminAllowed: true,
                            staffAllowed: false,
                          ),
                          const _PermissionRow(
                            capability:
                                'Manage staff accounts & store compliance settings',
                            adminAllowed: true,
                            staffAllowed: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String capability;
  final bool adminAllowed;
  final bool staffAllowed;

  const _PermissionRow({
    required this.capability,
    required this.adminAllowed,
    required this.staffAllowed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final pills = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        StatusPill(
          label: adminAllowed ? 'Admin: Yes' : 'Admin: No',
          tone: adminAllowed ? StatusTone.success : StatusTone.danger,
        ),
        StatusPill(
          label: staffAllowed ? 'Staff: Yes' : 'Staff: No',
          tone: staffAllowed ? StatusTone.success : StatusTone.danger,
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 500) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(capability, style: const TextStyle(fontSize: 13.5)),
                const SizedBox(height: 8),
                pills,
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: Text(capability, style: const TextStyle(fontSize: 13.5)),
              ),
              const SizedBox(width: 12),
              pills,
            ],
          );
        },
      ),
    );
  }
}
