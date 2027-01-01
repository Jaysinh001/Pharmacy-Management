import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/staff_service.dart';

class StaffManagementScreen extends StatefulWidget {
  final AppUser currentUser;

  const StaffManagementScreen({super.key, required this.currentUser});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  final _staffService = StaffService();

  Future<void> _openCreateDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    String role = 'staff';
    bool saving = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: const Text('Create Staff / Admin Account'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error!,
                        style:
                            TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
                    ),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name *'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Name required'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email *'),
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
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: const [
                      DropdownMenuItem(value: 'staff', child: Text('Staff')),
                      DropdownMenuItem(value: 'admin', child: Text('Admin')),
                    ],
                    onChanged: (v) {
                      if (v != null) setInner(() => role = v);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setInner(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await _staffService.createStaffUser(
                          email: emailCtrl.text,
                          password: pwdCtrl.text,
                          displayName: nameCtrl.text,
                          role: role,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setInner(() {
                          saving = false;
                          error = e.toString();
                        });
                      }
                    },
              child: Text(saving ? 'Creating…' : 'Create User'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Staff & Administrator Accounts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              FilledButton.icon(
                onPressed: _openCreateDialog,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Add Staff / Admin'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder<List<AppUser>>(
            stream: _staffService.streamUsers(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final users = snap.data!;
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: users.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final u = users[idx];
                  final isSelf = u.uid == widget.currentUser.uid;
                  return Card(
                    child: ListTile(
                      title: Text('${u.displayName}${isSelf ? " (You)" : ""}'),
                      subtitle: Text('${u.email} • UID: ${u.uid}'),
                      trailing: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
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
                              DropdownMenuItem(value: 'staff', child: Text('staff')),
                              DropdownMenuItem(value: 'admin', child: Text('admin')),
                            ],
                          ),
                          Switch(
                            value: u.active,
                            onChanged: isSelf
                                ? null
                                : (val) => _staffService.updateStaffUser(
                                      user: u,
                                      displayName: u.displayName,
                                      role: u.role,
                                      active: val,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
