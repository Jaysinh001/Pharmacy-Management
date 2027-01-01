import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../services/snapshot_service.dart';
import '../state/admin_data_store.dart';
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
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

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
    _NavItem(id: 'dashboard', label: 'Dashboard', icon: Icons.grid_view_rounded),
    _NavItem(id: 'pos', label: 'Barcode Sale', icon: Icons.qr_code_scanner_rounded),
    _NavItem(id: 'inventory', label: 'Inventory', icon: Icons.medication_outlined),
    _NavItem(id: 'batches', label: 'Batches & Expiry', icon: Icons.event_busy_outlined),
    _NavItem(id: 'returns', label: 'Returns', icon: Icons.assignment_return_outlined),
    _NavItem(id: 'import', label: 'CSV / Excel Import', icon: Icons.upload_file_outlined),
    _NavItem(id: 'snapshot', label: 'Snapshot & QR', icon: Icons.qr_code_2_rounded),
    _NavItem(
      id: 'reports',
      label: 'Reports & Backup',
      icon: Icons.analytics_outlined,
      adminOnly: true,
    ),
    _NavItem(
      id: 'staff',
      label: 'Staff & Roles',
      icon: Icons.people_outline_rounded,
      adminOnly: true,
    ),
    _NavItem(
      id: 'settings',
      label: 'Store & Compliance',
      icon: Icons.tune_rounded,
      adminOnly: true,
    ),
  ];

  late final AdminDataStore _dataStore;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _dataStore = AdminDataStore()..start(isAdmin: widget.session.isAdmin);
  }

  @override
  void dispose() {
    _dataStore.dispose();
    super.dispose();
  }

  void _navigateToId(String id, List<_NavItem> items) {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx != -1 && idx != _selectedIndex) {
      setState(() => _selectedIndex = idx);
    }
  }

  Widget _buildBody(String id, List<_NavItem> items) {
    final user = widget.session.currentUser!;
    final config = widget.session.storeConfig;
    return switch (id) {
      'dashboard' => DashboardScreen(
          key: const ValueKey('dashboard'),
          user: user,
          storeConfig: config,
          dataStore: _dataStore,
          onNavigate: (target) => _navigateToId(target, items),
        ),
      'pos' => BarcodeSaleScreen(
          key: const ValueKey('pos'),
          user: user,
          storeConfig: config,
          dataStore: _dataStore,
        ),
      'inventory' => InventoryScreen(
          key: const ValueKey('inventory'),
          user: user,
          storeConfig: config,
          dataStore: _dataStore,
        ),
      'batches' => BatchesExpiryScreen(
          key: const ValueKey('batches'),
          user: user,
          dataStore: _dataStore,
        ),
      'returns' => ReturnsScreen(
          key: const ValueKey('returns'),
          user: user,
          dataStore: _dataStore,
        ),
      'import' => CsvImportScreen(
          key: const ValueKey('import'),
          user: user,
          storeConfig: config,
          dataStore: _dataStore,
        ),
      'snapshot' => SnapshotQrScreen(
          key: const ValueKey('snapshot'),
          user: user,
          storeConfig: config,
          dataStore: _dataStore,
        ),
      'reports' => ReportsAuditScreen(
          key: const ValueKey('reports'),
          dataStore: _dataStore,
        ),
      'staff' => StaffManagementScreen(
          key: const ValueKey('staff'),
          currentUser: user,
        ),
      'settings' => StoreSettingsScreen(
          key: const ValueKey('settings'),
          storeConfig: config,
          dataStore: _dataStore,
        ),
      _ => const SizedBox.shrink(),
    };
  }

  void _openAlertsCurtain(
    BuildContext context,
    List<Product> products,
    List<InventoryBatch> batches,
    PublicSnapshotMeta? meta,
    List<_NavItem> visibleItems,
  ) {
    final now = DateTime.now();
    final expired = batches
        .where((b) =>
            b.status == 'active' &&
            b.quantity > 0 &&
            b.expiryBucketAt(now) == ExpiryBucket.expired)
        .toList();
    final soon30 = batches
        .where((b) =>
            b.status == 'active' &&
            b.quantity > 0 &&
            b.expiryBucketAt(now) == ExpiryBucket.days30)
        .toList();
    final outOrLow = products
        .where((p) => p.isActive && p.totalSellableStock <= 10)
        .toList()
      ..sort((a, b) => a.totalSellableStock.compareTo(b.totalSellableStock));
    final prodMap = _dataStore.productById;

    final snapshotStale = meta == null ||
        meta.updatedAt == null ||
        now.difference(meta.updatedAt!).inDays >= 7;

    showCurtainSheet(
      context: context,
      title: 'Operational Alerts',
      subtitle: 'Live expiry, low-stock & snapshot compliance notices',
      builder: (ctx) {
        final tokens = ctx.pharmacyColors;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (snapshotStale)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GrowingCard(
                  animateEntrance: false,
                  highlight: true,
                  onTap: () {
                    Navigator.pop(ctx);
                    _navigateToId('snapshot', visibleItems);
                  },
                  child: Row(
                    children: [
                      Icon(Icons.cloud_upload_outlined, color: tokens.danger),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Weekly Stock Snapshot Due',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              meta == null
                                  ? 'No public snapshot published yet.'
                                  : 'Last updated ${Formatters.dateTime(meta.updatedAt)}',
                              style: TextStyle(
                                  fontSize: 12.5, color: tokens.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            if (expired.isEmpty &&
                soon30.isEmpty &&
                outOrLow.isEmpty &&
                !snapshotStale)
              GreyShapesBackdrop(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 40, color: tokens.success),
                      const SizedBox(height: 10),
                      const Text(
                        'All Clear',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'No expired batches, critical low stock, or overdue snapshots.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: tokens.inkSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            for (final b in expired.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GrowingCard(
                  animateEntrance: false,
                  highlight: true,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    Navigator.pop(ctx);
                    _navigateToId('batches', visibleItems);
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prodMap[b.productId]?.name ?? b.productId,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Batch ${b.batchNumber} • ${b.quantity} units • Exp ${Formatters.dateOnly(b.expiryDate)}',
                              style: TextStyle(
                                  fontSize: 12, color: tokens.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const StatusPill(
                          label: 'Expired', tone: StatusTone.danger),
                    ],
                  ),
                ),
              ),
            for (final b in soon30.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GrowingCard(
                  animateEntrance: false,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    Navigator.pop(ctx);
                    _navigateToId('batches', visibleItems);
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prodMap[b.productId]?.name ?? b.productId,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Batch ${b.batchNumber} • ${b.quantity} units • Exp ${Formatters.dateOnly(b.expiryDate)}',
                              style: TextStyle(
                                  fontSize: 12, color: tokens.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const StatusPill(
                          label: '≤ 30 Days', tone: StatusTone.warning),
                    ],
                  ),
                ),
              ),
            for (final p in outOrLow.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GrowingCard(
                  animateEntrance: false,
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    Navigator.pop(ctx);
                    _navigateToId('inventory', visibleItems);
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              p.category.isNotEmpty
                                  ? p.category
                                  : p.genericName,
                              style: TextStyle(
                                  fontSize: 12, color: tokens.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(
                        label: p.totalSellableStock <= 0
                            ? 'Out of Stock'
                            : '${p.totalSellableStock} left',
                        tone: p.totalSellableStock <= 0
                            ? StatusTone.danger
                            : StatusTone.warning,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.currentUser!;
    final config = widget.session.storeConfig;
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;

    final visibleItems =
        _allItems.where((item) => !item.adminOnly || user.isAdmin).toList();

    if (_selectedIndex >= visibleItems.length) {
      _selectedIndex = 0;
    }
    final activeItem = visibleItems[_selectedIndex];
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 960;
    final isCompactRail = width >= 760 && width < 960;
    final titleText =
        config.pharmacyName.isNotEmpty ? config.pharmacyName : 'Pharmacy Admin';

    return CurtainReveal(
      child: Scaffold(
        backgroundColor: tokens.canvas,
        body: Row(
          children: [
            if (isWide || isCompactRail)
              RepaintBoundary(
                child: _GlidingSidebar(
                  titleText: titleText,
                  storeMode: config.storeMode,
                  items: visibleItems,
                  selectedIndex: _selectedIndex,
                  compact: isCompactRail,
                  onSelect: (idx) {
                    if (idx != _selectedIndex) {
                      setState(() => _selectedIndex = idx);
                    }
                  },
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  // Top Utility Bar
                  Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: EdgeInsets.symmetric(
                      horizontal: width < 640 ? 12 : 20,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: tokens.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (!isWide && !isCompactRail)
                          IconButton(
                            tooltip: 'Menu',
                            onPressed: () {
                              showCurtainSheet(
                                context: context,
                                title: titleText,
                                subtitle:
                                    '${user.displayName} • ${user.role.toUpperCase()}',
                                width: 300,
                                builder: (ctx) => ListView(
                                  padding: const EdgeInsets.all(12),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          12, 4, 12, 12),
                                      child: StatusPill(
                                        label:
                                            '${config.storeMode.toUpperCase()} MODE',
                                        tone: config.isHospitalMode
                                            ? StatusTone.info
                                            : StatusTone.success,
                                      ),
                                    ),
                                    for (var i = 0;
                                        i < visibleItems.length;
                                        i++)
                                      ListTile(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        selected: i == _selectedIndex,
                                        selectedTileColor: scheme.primary,
                                        selectedColor: Colors.white,
                                        leading: Icon(visibleItems[i].icon),
                                        title: Text(visibleItems[i].label),
                                        onTap: () {
                                          setState(() => _selectedIndex = i);
                                          Navigator.pop(ctx);
                                        },
                                      ),
                                  ],
                                ),
                              );
                            },
                            icon: const Icon(Icons.menu_rounded),
                          ),
                        if (!isWide && !isCompactRail) ...[
                          Expanded(
                            child: Text(
                              titleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (width >= 640) ...[
                          StatusPill(
                            label: '${config.storeMode.toUpperCase()} MODE',
                            tone: config.isHospitalMode
                                ? StatusTone.info
                                : StatusTone.success,
                          ),
                          const Spacer(),
                        ],
                        // Scoped AnimatedBuilder ONLY for the notification bell
                        AnimatedBuilder(
                          animation: _dataStore,
                          builder: (context, _) {
                            final alertCount =
                                _dataStore.computeAlertCount(DateTime.now());
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                IconButton(
                                  tooltip: 'Operational Alerts',
                                  onPressed: () => _openAlertsCurtain(
                                    context,
                                    _dataStore.products,
                                    _dataStore.batches,
                                    _dataStore.snapshotMeta,
                                    visibleItems,
                                  ),
                                  icon: const Icon(
                                      Icons.notifications_none_rounded),
                                ),
                                if (alertCount > 0)
                                  Positioned(
                                    right: 6,
                                    top: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: tokens.danger,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        alertCount > 99
                                            ? '99+'
                                            : '$alertCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        if (width >= 520) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 0,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: width < 760 ? 170 : 280,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: tokens.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(999),
                                  border:
                                      Border.all(color: tokens.borderSubtle),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      user.isAdmin
                                          ? Icons.verified_user_outlined
                                          : Icons.badge_outlined,
                                      size: 16,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        '${user.displayName.isNotEmpty ? user.displayName : user.email}, ${user.isAdmin ? "Owner/Admin" : "Staff"}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: tokens.inkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Sign Out',
                          onPressed: () => widget.session.signOut(),
                          icon: const Icon(Icons.logout_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                  // Main Content Area with Page Slide
                  Expanded(
                    child: PageSlideSwitcher(
                      activeIndex: _selectedIndex,
                      child: _buildBody(activeItem.id, visibleItems),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Persistent sidebar with smooth Tab Glide vertical pill indicator.
class _GlidingSidebar extends StatelessWidget {
  final String titleText;
  final String storeMode;
  final List<_NavItem> items;
  final int selectedIndex;
  final bool compact;
  final ValueChanged<int> onSelect;

  const _GlidingSidebar({
    required this.titleText,
    required this.storeMode,
    required this.items,
    required this.selectedIndex,
    required this.compact,
    required this.onSelect,
  });

  static const double _itemHeight = 44.0;
  static const double _itemGap = 4.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final width = compact ? 78.0 : 246.0;

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              20,
              compact ? 14 : 16,
              18,
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.local_pharmacy_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Admin Workspace',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
              child: SizedBox(
                height: items.length * (_itemHeight + _itemGap),
                child: Stack(
                  children: [
                    // Gliding pill highlight (Tab Glide)
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      top: selectedIndex * (_itemHeight + _itemGap),
                      left: 0,
                      right: 0,
                      height: _itemHeight,
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: _itemGap),
                            child: SizedBox(
                              height: _itemHeight,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => onSelect(i),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 0 : 14,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: compact
                                          ? MainAxisAlignment.center
                                          : MainAxisAlignment.start,
                                      children: [
                                        Icon(
                                          items[i].icon,
                                          size: 19,
                                          color: i == selectedIndex
                                              ? Colors.white
                                              : tokens.inkSecondary,
                                        ),
                                        if (!compact) ...[
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              items[i].label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: i == selectedIndex
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                color: i == selectedIndex
                                                    ? Colors.white
                                                    : tokens.inkPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.all(14),
              child: GreyShapesBackdrop(
                borderRadius: 14,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'UP FSDA/OC/2026-27/3208\n${storeMode.toUpperCase()} Compliance',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: tokens.inkSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
