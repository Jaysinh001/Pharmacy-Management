import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/file_downloader.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../services/inventory_service.dart';
import '../state/admin_data_store.dart';
import 'inventory_screen.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class BatchesExpiryScreen extends StatefulWidget {
  final AppUser user;
  final AdminDataStore dataStore;

  const BatchesExpiryScreen({
    super.key,
    required this.user,
    required this.dataStore,
  });

  @override
  State<BatchesExpiryScreen> createState() => _BatchesExpiryScreenState();
}

class _BatchesExpiryScreenState extends State<BatchesExpiryScreen> {
  final _inventoryService = InventoryService();
  String _filter = 'alerts';
  String _query = '';

  Future<void> _writeOffExpired(InventoryBatch batch, String productName) async {
    final shakeCtrl = SoftShakeController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const DrawnUnderline(child: Text('Write Off Expired Batch?')),
        content: SoftShake(
          controller: shakeCtrl,
          child: Text(
            'This will mark $productName — Batch ${batch.batchNumber} (${batch.quantity} units) as expired with 0 sellable units and log an immutable audit entry.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.pharmacyColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm Write Off'),
          ),
        ],
      ),
    );
    shakeCtrl.dispose();
    if (confirmed != true) return;
    await _inventoryService.adjustOrWriteOffBatch(
      batch: batch,
      newQuantity: 0,
      markExpiredWriteOff: true,
      reason: 'Expired batch write-off (${batch.batchNumber})',
      actor: widget.user,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Batch ${batch.batchNumber} written off.')),
      );
    }
  }

  Future<void> _adjustBatch(InventoryBatch batch, String productName) async {
    final qtyCtrl = TextEditingController(text: batch.quantity.toString());
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final shakeCtrl = SoftShakeController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: DrawnUnderline(
          child: Text('Adjust Stock — ${batch.batchNumber}'),
        ),
        content: SoftShake(
          controller: shakeCtrl,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SizedBox(
              width: double.maxFinite,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(productName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'New Unit Quantity'),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        return n == null || n < 0
                            ? 'Enter non-negative integer'
                            : null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: reasonCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Reason (for audit log) *'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Reason is required'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              } else {
                shakeCtrl.shake();
              }
            },
            child: const Text('Apply Adjustment'),
          ),
        ],
      ),
    );
    shakeCtrl.dispose();
    if (confirmed != true) return;

    await _inventoryService.adjustOrWriteOffBatch(
      batch: batch,
      newQuantity: int.parse(qtyCtrl.text.trim()),
      markExpiredWriteOff: false,
      reason: reasonCtrl.text.trim(),
      actor: widget.user,
    );
  }

  Future<void> _pickProductAndAddBatch(List<Product> products) async {
    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Create a product first before adding a batch.')),
      );
      return;
    }
    Product selected = products.first;
    final picked = await showDialog<Product>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: const DrawnUnderline(child: Text('Select Medicine for Batch')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SizedBox(
              width: double.maxFinite,
              child: DropdownButtonFormField<Product>(
                isExpanded: true,
                initialValue: selected,
                items: products
                    .map((p) => DropdownMenuItem(
                        value: p,
                        child: Text(p.name, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setInner(() => selected = v);
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await showDialog<bool>(
      context: context,
      builder: (_) => AddBatchDialog(
        product: picked,
        actor: widget.user,
        inventoryService: _inventoryService,
      ),
    );
  }

  Future<bool> _exportExpiryCsv(
    List<InventoryBatch> batches,
    Map<String, Product> productMap,
    DateTime now,
  ) async {
    final buf = StringBuffer();
    buf.writeln(
        'Medicine,Batch,ExpiryDate,Qty,Status,Bucket,UnitCost,ValueAtRisk,Supplier');
    for (final b in batches) {
      final pName = productMap[b.productId]?.name ?? b.productId;
      final unitCost = b.purchasePrice > 0 ? b.purchasePrice : b.ptc;
      final val = unitCost * b.quantity;
      buf.writeln([
        pName,
        b.batchNumber,
        Formatters.dateOnly(b.expiryDate),
        b.quantity,
        b.status,
        b.expiryBucketAt(now).name,
        unitCost.toStringAsFixed(2),
        val.toStringAsFixed(2),
        b.supplierName,
      ].map(Formatters.csvCell).join(','));
    }
    await downloadTextFile(
      filename: 'batches-expiry-${DateTime.now().millisecondsSinceEpoch}.csv',
      content: buf.toString(),
      mimeType: 'text/csv;charset=utf-8',
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final tokens = context.pharmacyColors;
    final screenW = MediaQuery.sizeOf(context).width;
    final hPad = screenW < 620 ? 16.0 : 24.0;
    final compactRows = screenW < 880;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        final products = store.products;
        final productMap = store.productById;
        final allBatches = store.batches;

        final expiredList = allBatches
            .where((b) =>
                b.status == 'active' &&
                b.quantity > 0 &&
                b.expiryBucketAt(now) == ExpiryBucket.expired)
            .toList();
        final d30List = allBatches
            .where((b) =>
                b.status == 'active' &&
                b.quantity > 0 &&
                b.expiryBucketAt(now) == ExpiryBucket.days30)
            .toList();
        final d90List = allBatches
            .where((b) =>
                b.status == 'active' &&
                b.quantity > 0 &&
                (b.expiryBucketAt(now) == ExpiryBucket.days30 ||
                    b.expiryBucketAt(now) == ExpiryBucket.days60 ||
                    b.expiryBucketAt(now) == ExpiryBucket.days90))
            .toList();

        final valueAtRisk = [...expiredList, ...d90List].fold<double>(
          0.0,
          (sum, b) =>
              sum +
              b.quantity * (b.purchasePrice > 0 ? b.purchasePrice : b.ptc),
        );

        final filtered = allBatches.where((b) {
          final bucket = b.expiryBucketAt(now);
          final passBucket = switch (_filter) {
            'expired' => b.status == 'active' &&
                b.quantity > 0 &&
                bucket == ExpiryBucket.expired,
            '30' => b.status == 'active' &&
                b.quantity > 0 &&
                bucket == ExpiryBucket.days30,
            '60' => b.status == 'active' &&
                b.quantity > 0 &&
                bucket == ExpiryBucket.days60,
            '90' => b.status == 'active' &&
                b.quantity > 0 &&
                bucket == ExpiryBucket.days90,
            'alerts' => b.status == 'active' &&
                b.quantity > 0 &&
                bucket != ExpiryBucket.safe,
            _ => true,
          };
          if (!passBucket) return false;
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          final pName = (productMap[b.productId]?.name ?? '').toLowerCase();
          return pName.contains(q) ||
              b.batchNumber.toLowerCase().contains(q) ||
              b.supplierName.toLowerCase().contains(q);
        }).toList();

        return ShrinkingHeadlineScaffold(
          title: 'Batches & Expiry',
          subtitle: 'Track shelf-life horizons, FEFO priority & value at risk',
          actions: [
            TickActionButton(
              outlined: true,
              icon: Icons.download_outlined,
              label: 'Export CSV',
              successLabel: 'Exported',
              onPressed: filtered.isEmpty
                  ? null
                  : () => _exportExpiryCsv(filtered, productMap, now),
            ),
            FilledButton.icon(
              onPressed: () => _pickProductAndAddBatch(products),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Batch'),
            ),
          ],
          slivers: [
            if (!store.batchesReady)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 24),
                sliver: const SliverToBoxAdapter(
                  child: GreyShapesSkeleton(rows: 5),
                ),
              )
            else ...[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final cols = w >= 920 ? 4 : (w >= 560 ? 2 : 1);
                          final cardW = (w - (cols - 1) * 14) / cols;
                          return Wrap(
                            spacing: 14,
                            runSpacing: 14,
                            children: [
                              _ExpiryStatCard(
                                staggerIndex: 0,
                                width: cardW,
                                label: 'Expired, remove now',
                                value: '${expiredList.length}',
                                highlight: expiredList.isNotEmpty,
                                tone: StatusTone.danger,
                              ),
                              _ExpiryStatCard(
                                staggerIndex: 1,
                                width: cardW,
                                label: 'Within 30 days',
                                value: '${d30List.length}',
                                tone: StatusTone.warning,
                              ),
                              _ExpiryStatCard(
                                staggerIndex: 2,
                                width: cardW,
                                label: 'Within 90 days',
                                value: '${d90List.length}',
                                tone: StatusTone.info,
                              ),
                              _ExpiryStatCard(
                                staggerIndex: 3,
                                width: cardW,
                                label: 'Value at risk (≤90d)',
                                value: Formatters.currency(valueAtRisk),
                                tone: StatusTone.neutral,
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      GrowingCard(
                        animateEntrance: false,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              decoration: const InputDecoration(
                                hintText:
                                    'Search by medicine, batch number or supplier',
                                prefixIcon: Icon(Icons.search_rounded),
                              ),
                              onChanged: (v) => setState(() => _query = v),
                            ),
                            const SizedBox(height: 12),
                            GlidingTabBar<String>(
                              selectedValue: _filter,
                              onChanged: (v) => setState(() => _filter = v),
                              items: [
                                GlidingTabItem(
                                  value: 'alerts',
                                  label: 'Alerts (≤90d)',
                                  badgeCount:
                                      expiredList.length + d90List.length,
                                ),
                                GlidingTabItem(
                                  value: 'expired',
                                  label: 'Expired',
                                  badgeCount: expiredList.length,
                                ),
                                GlidingTabItem(
                                  value: '30',
                                  label: '≤ 30 Days',
                                  badgeCount: d30List.length,
                                ),
                                const GlidingTabItem(
                                  value: '60',
                                  label: '31–60 Days',
                                ),
                                const GlidingTabItem(
                                  value: '90',
                                  label: '61–90 Days',
                                ),
                                GlidingTabItem(
                                  value: 'all',
                                  label: 'All Batches',
                                  badgeCount: allBatches.length,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
                  sliver: SliverToBoxAdapter(
                    child: GreyShapesBackdrop(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            'No batches match the selected filter.',
                            style: TextStyle(color: tokens.inkSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BatchRowCard(
                        compact: compactRows,
                        batch: filtered[i],
                        productName: productMap[filtered[i].productId]?.name ??
                            filtered[i].productId,
                        now: now,
                        onWriteOff: () => _writeOffExpired(
                          filtered[i],
                          productMap[filtered[i].productId]?.name ??
                              filtered[i].productId,
                        ),
                        onAdjust: () => _adjustBatch(
                          filtered[i],
                          productMap[filtered[i].productId]?.name ??
                              filtered[i].productId,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ExpiryStatCard extends StatelessWidget {
  final int staggerIndex;
  final double width;
  final String label;
  final String value;
  final StatusTone tone;
  final bool highlight;

  const _ExpiryStatCard({
    required this.staggerIndex,
    required this.width,
    required this.label,
    required this.value,
    required this.tone,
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: tokens.inkSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchRowCard extends StatelessWidget {
  final bool compact;
  final InventoryBatch batch;
  final String productName;
  final DateTime now;
  final VoidCallback onWriteOff;
  final VoidCallback onAdjust;

  const _BatchRowCard({
    required this.compact,
    required this.batch,
    required this.productName,
    required this.now,
    required this.onWriteOff,
    required this.onAdjust,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final bucket = batch.expiryBucketAt(now);
    final (String statusLabel, StatusTone tone, String actionHint) =
        switch (bucket) {
      ExpiryBucket.expired => (
          'Expired',
          StatusTone.danger,
          'Block & write off'
        ),
      ExpiryBucket.days30 => ('≤ 30 days', StatusTone.danger, 'Sell first (FEFO)'),
      ExpiryBucket.days60 => (
          'Under 60 days',
          StatusTone.warning,
          'Sell first (FEFO)'
        ),
      ExpiryBucket.days90 => (
          'Under 90 days',
          StatusTone.warning,
          'Return to supplier'
        ),
      ExpiryBucket.safe => ('Safe', StatusTone.success, 'Healthy stock'),
    };

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$productName — Batch ${batch.batchNumber}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        ),
        const SizedBox(height: 3),
        Text(
          'Expiry: ${Formatters.dateOnly(batch.expiryDate)} • Qty: ${batch.quantity} • Status: ${batch.status} • $actionHint',
          style: TextStyle(fontSize: 12.5, color: tokens.inkSecondary),
        ),
      ],
    );

    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusPill(label: statusLabel, tone: tone),
        if (bucket == ExpiryBucket.expired &&
            batch.status == 'active' &&
            batch.quantity > 0)
          FilledButton.tonal(
            onPressed: onWriteOff,
            child: const Text('Write Off'),
          ),
        OutlinedButton(
          onPressed: onAdjust,
          child: const Text('Adjust Qty'),
        ),
      ],
    );

    return GrowingCard(
      animateEntrance: false,
      highlight: bucket == ExpiryBucket.expired &&
          batch.status == 'active' &&
          batch.quantity > 0,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 10),
                controls,
              ],
            )
          : Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: 12),
                controls,
              ],
            ),
    );
  }
}
