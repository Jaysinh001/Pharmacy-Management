import 'package:flutter/material.dart';
import '../state/session_controller.dart';
import 'barcode_sale_screen.dart';
import 'batches_expiry_screen.dart';
import 'csv_import_screen.dart';
import 'dashboard_screen.dart';
import 'inventory_screen.dart';
import 'reports_audit_screen.dart';
import 'returns_screen.dart';
import 'snapshot_qr_screen.dart';
import 'staff_management_screen.dart';
import 'store_settings_screen.dart';

class _NavItem {
  final String id;
  final String label;
  final IconData icon;
  final bool adminOnly;

  const _NavItem({
    required this.id,
    required this.label,
    required this.icon,
    this.adminOnly = false,
  });
}

class AdminShell extends StatefulWidget {
  final SessionController session;

  const AdminShell({super.key, required this.session});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const List<_NavItem> _allItems = [
    _NavItem(id: 'dashboard', label: 'Dashboard', icon: Icons.dashboard_outlined),
    _NavItem(id: 'pos', label: 'Barcode Sale', icon: Icons.qr_code_scanner),
    _NavItem(id: 'inventory', label: 'Inventory', icon: Icons.medication_outlined),
    _NavItem(id: 'batches', label: 'Batches & Expiry', icon: Icons.event_busy_outlined),
    _NavItem(id: 'returns', label: 'Returns', icon: Icons.assignment_return_outlined),
    _NavItem(id: 'import', label: 'CSV / Excel Import', icon: Icons.upload_file_outlined),
    _NavItem(id: 'snapshot', label: 'Snapshot & QR', icon: Icons.qr_code_2),
    _NavItem(
      id: 'reports',
      label: 'Reports & Backup',
      icon: Icons.analytics_outlined,
      adminOnly: true,
    ),
    _NavItem(
      id: 'staff',
      label: 'Staff & Roles',
      icon: Icons.people_outline,
      adminOnly: true,
    ),
    _NavItem(
      id: 'settings',
      label: 'Store & Compliance',
      icon: Icons.tune_outlined,
      adminOnly: true,
    ),
  ];

  int _selectedIndex = 0;

  void _navigateToId(String id, List<_NavItem> items) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx != -1) {
      setState(() => _selectedIndex = idx);
    }
  }

  Widget _buildBody(String id, List<_NavItem> items) {
    final user = widget.session.currentUser!;
    final config = widget.session.storeConfig;
    return switch (id) {
      'dashboard' => DashboardScreen(
          user: user,
          storeConfig: config,
          onNavigate: (target) => _navigateToId(target, items),
        ),
      'pos' => BarcodeSaleScreen(user: user, storeConfig: config),
      'inventory' => InventoryScreen(user: user, storeConfig: config),
      'batches' => BatchesExpiryScreen(user: user),
      'returns' => ReturnsScreen(user: user),
      'import' => CsvImportScreen(user: user, storeConfig: config),
      'snapshot' => SnapshotQrScreen(user: user, storeConfig: config),
      'reports' => const ReportsAuditScreen(),
      'staff' => StaffManagementScreen(currentUser: user),
      'settings' => StoreSettingsScreen(storeConfig: config),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.currentUser!;
    final config = widget.session.storeConfig;
    final visibleItems = _allItems
        .where((item) => !item.adminOnly || user.isAdmin)
        .toList();

    if (_selectedIndex >= visibleItems.length) {
      _selectedIndex = 0;
    }
    final activeItem = visibleItems[_selectedIndex];
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final titleText = config.pharmacyName.isNotEmpty
        ? config.pharmacyName
        : 'Pharmacy Admin';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                '$titleText — ${activeItem.label}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            Chip(
              label: Text(
                config.storeMode.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Chip(
                avatar: Icon(
                  user.isAdmin ? Icons.verified_user : Icons.badge_outlined,
                  size: 16,
                ),
                label: Text('${user.displayName} (${user.role})'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () => widget.session.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      drawer: isWide
          ? null
          : Drawer(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          titleText,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text('${user.displayName} • ${user.role.toUpperCase()}'),
                      ],
                    ),
                  ),
                  for (var i = 0; i < visibleItems.length; i++)
                    ListTile(
                      leading: Icon(visibleItems[i].icon),
                      title: Text(visibleItems[i].label),
                      selected: i == _selectedIndex,
                      onTap: () {
                        setState(() => _selectedIndex = i);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: _selectedIndex,
              extended: MediaQuery.sizeOf(context).width >= 1200,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: visibleItems
                  .map(
                    (e) => NavigationRailDestination(
                      icon: Icon(e.icon),
                      label: Text(e.label),
                    ),
                  )
                  .toList(),
            ),
          if (isWide) const VerticalDivider(width: 1),
          Expanded(
            child: _buildBody(activeItem.id, visibleItems),
          ),
        ],
      ),
    );
  }
}
