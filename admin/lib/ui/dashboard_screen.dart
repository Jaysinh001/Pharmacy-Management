import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/sale_record.dart';
import '../models/store_config.dart';
import '../services/reports_service.dart';
import '../services/snapshot_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class DashboardScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;
  final void Function(String destinationId) onNavigate;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.dataStore,
    required this.onNavigate,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _snapshotService = SnapshotService();
  int? _hoveredBarIdx;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final storeName = widget.storeConfig.pharmacyName.isNotEmpty
        ? widget.storeConfig.pharmacyName
        : 'Pharmacy Operations';

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        return _buildContent(
          context,
          now: now,
          storeName: storeName,
          loading: !store.productsReady || !store.batchesReady,
          products: store.products,
          batches: store.batches,
          meta: store.snapshotMeta,
          recentSales: store.recentSales,
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required DateTime now,
    required String storeName,
    required bool loading,
    required List<Product> products,
    required List<InventoryBatch> batches,
    required PublicSnapshotMeta? meta,
    required List<SaleRecord> recentSales,
  }) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;

    final activeProducts = products.where((p) => p.isActive).toList();
    final outOfStock =
        activeProducts.where((p) => p.totalSellableStock <= 0).toList();
    final lowStock = activeProducts
        .where((p) => p.totalSellableStock > 0 && p.totalSellableStock <= 10)
        .toList();

    final expiredBatches = batches
        .where((b) =>
            b.status == 'active' &&
            b.quantity > 0 &&
            b.expiryBucketAt(now) == ExpiryBucket.expired)
        .toList();
    final exp30 = batches
        .where((b) =>
            b.status == 'active' &&
            b.quantity > 0 &&
            b.expiryBucketAt(now) == ExpiryBucket.days30)
        .toList();
    final exp90 = batches
        .where((b) =>
            b.status == 'active' &&
            b.quantity > 0 &&
            (b.expiryBucketAt(now) == ExpiryBucket.days30 ||
                b.expiryBucketAt(now) == ExpiryBucket.days60 ||
                b.expiryBucketAt(now) == ExpiryBucket.days90))
        .toList();

    final today = DateTime(now.year, now.month, now.day);
    final todaySales = recentSales.where((s) {
      final d = s.createdAt.toLocal();
      return d.year == today.year &&
          d.month == today.month &&
          d.day == today.day;
    }).toList();
    final todayRevenue =
        todaySales.fold<double>(0, (sum, s) => sum + s.totalAmount);
    final dailySeries = ReportsService.buildDailySalesSeries(recentSales,
        days: 7, now: now);

    final complianceReady = widget.storeConfig.pharmacyName.isNotEmpty &&
        widget.storeConfig.form20Number.isNotEmpty &&
        widget.storeConfig.form21Number.isNotEmpty &&
        widget.storeConfig.pharmacist.registrationNumber.isNotEmpty;

    final snapshotDue = meta == null ||
        meta.updatedAt == null ||
        now.difference(meta.updatedAt!).inDays >= 7;

    final productMap = widget.dataStore.productById;

    return ShrinkingHeadlineScaffold(
      title: 'Dashboard',
      subtitle:
          '$storeName • ${DateFormat('EEEE, d MMM yyyy').format(now)}',
      actions: [
        FilledButton.icon(
          onPressed: () => widget.onNavigate('pos'),
          icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
          label: const Text('New Barcode Sale'),
        ),
      ],
      body: loading
          ? const GreyShapesSkeleton(rows: 5)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Growing KPI Cards Grid
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 1020 ? 4 : (w >= 620 ? 2 : 1);
                    final cardW = (w - (cols - 1) * 14) / cols;

                    final kpis = <Widget>[
                      if (widget.user.isAdmin) ...[
                        _KpiMetricCard(
                          staggerIndex: 0,
                          width: cardW,
                          label: "Today's Sales",
                          value: Formatters.currency(todayRevenue),
                          caption: '${todaySales.length} bill(s) completed today',
                          icon: Icons.payments_outlined,
                          accent: scheme.primary,
                          onTap: () => widget.onNavigate('reports'),
                        ),
                        _KpiMetricCard(
                          staggerIndex: 1,
                          width: cardW,
                          label: 'Bills Today',
                          value: '${todaySales.length}',
                          caption: 'Tap to inspect monthly reports',
                          icon: Icons.receipt_long_outlined,
                          accent: scheme.secondary,
                          onTap: () => widget.onNavigate('reports'),
                        ),
                      ] else ...[
                        _KpiMetricCard(
                          staggerIndex: 0,
                          width: cardW,
                          label: 'Active Medicines',
                          value: '${activeProducts.length}',
                          caption: '${outOfStock.length} out of stock',
                          icon: Icons.medication_outlined,
                          accent: scheme.primary,
                          onTap: () => widget.onNavigate('inventory'),
                        ),
                        _KpiMetricCard(
                          staggerIndex: 1,
                          width: cardW,
                          label: 'Public Snapshot',
                          value: meta != null ? 'v${meta.version}' : 'Pending',
                          caption: meta != null
                              ? '${meta.totalProducts} items live'
                              : 'Publish required',
                          icon: Icons.cloud_done_outlined,
                          accent: scheme.secondary,
                          highlight: snapshotDue,
                          onTap: () => widget.onNavigate('snapshot'),
                        ),
                      ],
                      _KpiMetricCard(
                        staggerIndex: 2,
                        width: cardW,
                        label: 'Low / Out of Stock',
                        value: '${lowStock.length + outOfStock.length}',
                        caption:
                            '${lowStock.length} low (≤10) • ${outOfStock.length} out',
                        icon: Icons.inventory_2_outlined,
                        accent: tokens.warning,
                        highlight: outOfStock.isNotEmpty,
                        onTap: () => widget.onNavigate('inventory'),
                      ),
                      _KpiMetricCard(
                        staggerIndex: 3,
                        width: cardW,
                        label: 'Expiring ≤ 30 Days',
                        value: '${exp30.length + expiredBatches.length}',
                        caption:
                            '${expiredBatches.length} expired • ${exp90.length} within 90d',
                        icon: Icons.event_busy_outlined,
                        accent: tokens.danger,
                        highlight: expiredBatches.isNotEmpty,
                        onTap: () => widget.onNavigate('batches'),
                      ),
                    ];

                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: kpis,
                    );
                  },
                ),
                const SizedBox(height: 20),

                // 2. Gallery Stretch: Quick Workflows
                const SectionHeader(
                  title: 'Quick Workflows',
                  subtitle: 'Hover or tap any workspace card to launch',
                ),
                const SizedBox(height: 12),
                GalleryStretchStrip(
                  items: [
                    GalleryStretchItem(
                      title: 'Barcode POS',
                      subtitle: 'FEFO auto-batch & printable PDF bills',
                      metric: 'Instant counter billing',
                      icon: Icons.qr_code_scanner_rounded,
                      accentColor: scheme.primary,
                      onTap: () => widget.onNavigate('pos'),
                    ),
                    GalleryStretchItem(
                      title: 'Add Batch Stock',
                      subtitle: 'Record supplier invoice, PTR/PTC & expiry',
                      metric: '${batches.length} total batches',
                      icon: Icons.add_box_outlined,
                      accentColor: scheme.secondary,
                      onTap: () => widget.onNavigate('batches'),
                    ),
                    GalleryStretchItem(
                      title: 'CSV / Excel Import',
                      subtitle: '4-step validated stock & POS sales import',
                      metric: 'Dry-run error check',
                      icon: Icons.upload_file_outlined,
                      accentColor: tokens.info,
                      onTap: () => widget.onNavigate('import'),
                    ),
                    GalleryStretchItem(
                      title: 'Snapshot & QR',
                      subtitle: 'Update public stock & print counter card',
                      metric: snapshotDue ? 'Update due' : 'Up to date',
                      icon: Icons.qr_code_2_rounded,
                      accentColor: snapshotDue ? tokens.warning : tokens.success,
                      onTap: () => widget.onNavigate('snapshot'),
                    ),
                    if (widget.user.isAdmin)
                      GalleryStretchItem(
                        title: 'Reports & Backup',
                        subtitle: 'Monthly revenue, audit trail & JSON export',
                        metric: 'Admin analytics',
                        icon: Icons.analytics_outlined,
                        accentColor: tokens.inkPrimary,
                        onTap: () => widget.onNavigate('reports'),
                      ),
                  ],
                ),
                const SizedBox(height: 20),

                // 3. Chart / Health + Needs Attention Row
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 900;
                    final chartCard = GrowingCard(
                      staggerIndex: 4,
                      child: widget.user.isAdmin
                          ? _Sales7DayChart(
                              points: dailySeries,
                              hoveredIdx: _hoveredBarIdx,
                              onHover: (idx) =>
                                  setState(() => _hoveredBarIdx = idx),
                            )
                          : _InventoryHealthPanel(
                              activeCount: activeProducts.length,
                              lowCount: lowStock.length,
                              outCount: outOfStock.length,
                            ),
                    );

                    final attentionCard = GrowingCard(
                      staggerIndex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DrawnUnderline(
                            child: Text(
                              'Needs Attention',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(height: 14),
                          GreyShapesBackdrop(
                            borderRadius: 12,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      StatusPill(
                                        label: snapshotDue
                                            ? 'Snapshot Due'
                                            : 'Snapshot Current',
                                        tone: snapshotDue
                                            ? StatusTone.warning
                                            : StatusTone.success,
                                      ),
                                      const Spacer(),
                                      if (meta != null)
                                        Text(
                                          'v${meta.version}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: tokens.inkSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    meta != null
                                        ? 'Last published ${Formatters.dateTime(meta.updatedAt)} (${meta.totalProducts} products live).'
                                        : 'No public stock snapshot published yet. Customers cannot search stock until published.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TickActionButton(
                                    label: 'Publish Snapshot Now',
                                    loadingLabel: 'Publishing…',
                                    successLabel: 'Published',
                                    icon: Icons.publish_rounded,
                                    onPressed: () async {
                                      try {
                                        await _snapshotService
                                            .publishPublicSnapshot(
                                          storeConfig: widget.storeConfig,
                                          actor: widget.user,
                                        );
                                        return true;
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                                content: Text(
                                                    'Snapshot failed: $e')),
                                          );
                                        }
                                        return false;
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Icon(
                                complianceReady
                                    ? Icons.verified_rounded
                                    : Icons.warning_amber_rounded,
                                size: 20,
                                color: complianceReady
                                    ? tokens.success
                                    : tokens.warning,
                              ),
                              Text(
                                complianceReady
                                    ? 'UP FSDA/OC/2026-27/3208 credentials ready'
                                    : 'Complete Form 20/21 & Pharmacist details',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (widget.user.isAdmin)
                                DrawnUnderline(
                                  active: false,
                                  onTap: () => widget.onNavigate('settings'),
                                  child: Text(
                                    'Review',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: chartCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: attentionCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        chartCard,
                        const SizedBox(height: 16),
                        attentionCard,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),

                // 4. Priority Alerts Table
                GrowingCard(
                  staggerIndex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: 'Priority Stock & Expiry Feed',
                        subtitle:
                            'Tap any alert to resolve expired batches or replenish low stock',
                        trailing: DrawnUnderline(
                          active: false,
                          onTap: () => widget.onNavigate('batches'),
                          child: Text(
                            'View all batches →',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (expiredBatches.isEmpty &&
                          exp30.isEmpty &&
                          lowStock.isEmpty &&
                          outOfStock.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'No urgent expiry or stock alerts right now.',
                            style: TextStyle(color: tokens.inkSecondary),
                          ),
                        )
                      else
                        Column(
                          children: [
                            for (final b in expiredBatches.take(4))
                              _AlertRow(
                                type: 'Expired',
                                tone: StatusTone.danger,
                                item:
                                    '${productMap[b.productId]?.name ?? b.productId}, batch ${b.batchNumber}',
                                statusLabel: 'Remove ${b.quantity} units',
                                onTap: () => widget.onNavigate('batches'),
                              ),
                            for (final b in exp30.take(4))
                              _AlertRow(
                                type: 'Expiry',
                                tone: StatusTone.warning,
                                item:
                                    '${productMap[b.productId]?.name ?? b.productId}, batch ${b.batchNumber}',
                                statusLabel:
                                    'Exp ${Formatters.dateOnly(b.expiryDate)}',
                                onTap: () => widget.onNavigate('batches'),
                              ),
                            for (final p in [...outOfStock, ...lowStock].take(5))
                              _AlertRow(
                                type: p.totalSellableStock <= 0
                                    ? 'Out of stock'
                                    : 'Low stock',
                                tone: p.totalSellableStock <= 0
                                    ? StatusTone.danger
                                    : StatusTone.warning,
                                item: p.name,
                                statusLabel: '${p.totalSellableStock} units left',
                                onTap: () => widget.onNavigate('inventory'),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _KpiMetricCard extends StatelessWidget {
  final int staggerIndex;
  final double width;
  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;
  final bool highlight;
  final VoidCallback onTap;

  const _KpiMetricCard({
    required this.staggerIndex,
    required this.width,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return SizedBox(
      width: width,
      child: GrowingCard(
        staggerIndex: staggerIndex,
        highlight: highlight,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: tokens.inkSecondary,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: tokens.inkPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: tokens.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sales7DayChart extends StatelessWidget {
  final List<DailySalesPoint> points;
  final int? hoveredIdx;
  final ValueChanged<int?> onHover;

  const _Sales7DayChart({
    required this.points,
    required this.hoveredIdx,
    required this.onHover,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final maxRev = points.fold<double>(
      1.0,
      (m, p) => p.revenue > m ? p.revenue : m,
    );
    final total7d = points.fold<double>(0.0, (s, p) => s + p.revenue);
    final totalBills = points.fold<int>(0, (s, p) => s + p.bills);

    final hoveredPoint = (hoveredIdx != null &&
            hoveredIdx! >= 0 &&
            hoveredIdx! < points.length)
        ? points[hoveredIdx!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DrawnUnderline(
              child: Text(
                'Sales, last 7 days',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hoveredPoint != null) ...[
                  StatusPill(
                    label:
                        '${DateFormat('EEE d MMM').format(hoveredPoint.date)}: ${Formatters.currency(hoveredPoint.revenue)} (${hoveredPoint.bills})',
                    tone: StatusTone.info,
                  ),
                  const SizedBox(width: 10),
                ],
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Formatters.currency(total7d),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '$totalBills bill(s) total',
                      style: TextStyle(fontSize: 12, color: tokens.inkMuted),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 162,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < points.length; i++)
                Expanded(
                  child: MouseRegion(
                    onEnter: (_) => onHover(i),
                    onExit: (_) => onHover(null),
                    child: GestureDetector(
                      onTap: () => onHover(hoveredIdx == i ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeOutCubic,
                                  width: double.infinity,
                                  height: points[i].revenue <= 0
                                      ? 10
                                      : (126 * (points[i].revenue / maxRev))
                                          .clamp(14.0, 126.0),
                                  decoration: BoxDecoration(
                                    color: hoveredIdx == i
                                        ? scheme.primary
                                        : (points[i].revenue > 0
                                            ? scheme.primary
                                                .withValues(alpha: 0.72)
                                            : tokens.greyShapeMid),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                      bottom: Radius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              DateFormat('E').format(points[i].date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: hoveredIdx == i
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: hoveredIdx == i
                                    ? tokens.inkPrimary
                                    : tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InventoryHealthPanel extends StatelessWidget {
  final int activeCount;
  final int lowCount;
  final int outCount;

  const _InventoryHealthPanel({
    required this.activeCount,
    required this.lowCount,
    required this.outCount,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final healthyCount = (activeCount - lowCount - outCount).clamp(0, activeCount);
    final total = activeCount == 0 ? 1 : activeCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DrawnUnderline(
          child: Text(
            'Catalog Stock Distribution',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 18),
        _HealthBarRow(
          label: 'Healthy Stock (> 10 units)',
          count: healthyCount,
          fraction: healthyCount / total,
          color: tokens.success,
        ),
        const SizedBox(height: 12),
        _HealthBarRow(
          label: 'Low Stock (1–10 units)',
          count: lowCount,
          fraction: lowCount / total,
          color: tokens.warning,
        ),
        const SizedBox(height: 12),
        _HealthBarRow(
          label: 'Out of Stock (0 units)',
          count: outCount,
          fraction: outCount / total,
          color: tokens.danger,
        ),
      ],
    );
  }
}

class _HealthBarRow extends StatelessWidget {
  final String label;
  final int count;
  final double fraction;
  final Color color;

  const _HealthBarRow({
    required this.label,
    required this.count,
    required this.fraction,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            Text(
              '$count',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: tokens.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _AlertRow extends StatelessWidget {
  final String type;
  final StatusTone tone;
  final String item;
  final String statusLabel;
  final VoidCallback onTap;

  const _AlertRow({
    required this.type,
    required this.tone,
    required this.item,
    required this.statusLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 460) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        type,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.inkSecondary,
                        ),
                      ),
                      StatusPill(label: statusLabel, tone: tone),
                    ],
                  ),
                ],
              );
            }
            return Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Text(
                    type,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                StatusPill(label: statusLabel, tone: tone),
              ],
            );
          },
        ),
      ),
    );
  }
}
