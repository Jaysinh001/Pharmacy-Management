import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import '../services/inventory_service.dart';
import '../services/snapshot_service.dart';

class DashboardScreen extends StatelessWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final void Function(String destinationId) onNavigate;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final inventoryService = InventoryService();
    final snapshotService = SnapshotService();

    return StreamBuilder<List<Product>>(
      stream: inventoryService.streamProducts(),
      builder: (context, prodSnap) {
        return StreamBuilder<List<InventoryBatch>>(
          stream: inventoryService.streamAllBatches(),
          builder: (context, batchSnap) {
            return StreamBuilder<PublicSnapshotMeta?>(
              stream: snapshotService.streamSnapshotMeta(),
              builder: (context, metaSnap) {
                final products = prodSnap.data ?? const <Product>[];
                final batches = batchSnap.data ?? const <InventoryBatch>[];
                final meta = metaSnap.data;
                final now = DateTime.now();

                final outOfStock =
                    products.where((p) => p.isActive && p.totalSellableStock <= 0).length;
                final expiredCount = batches
                    .where((b) =>
                        b.status == 'active' &&
                        b.quantity > 0 &&
                        b.expiryBucketAt(now) == ExpiryBucket.expired)
                    .length;
                final exp30 = batches
                    .where((b) =>
                        b.status == 'active' &&
                        b.quantity > 0 &&
                        b.expiryBucketAt(now) == ExpiryBucket.days30)
                    .length;
                final exp90 = batches
                    .where((b) =>
                        b.status == 'active' &&
                        b.quantity > 0 &&
                        (b.expiryBucketAt(now) == ExpiryBucket.days30 ||
                            b.expiryBucketAt(now) == ExpiryBucket.days60 ||
                            b.expiryBucketAt(now) == ExpiryBucket.days90))
                    .length;

                final complianceReady = storeConfig.pharmacyName.isNotEmpty &&
                    storeConfig.form20Number.isNotEmpty &&
                    storeConfig.form21Number.isNotEmpty &&
                    storeConfig.pharmacist.registrationNumber.isNotEmpty;

                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _KpiCard(
                          title: 'Active Medicines',
                          value: '${products.where((p) => p.isActive).length}',
                          icon: Icons.medication,
                          onTap: () => onNavigate('inventory'),
                        ),
                        _KpiCard(
                          title: 'Out of Stock',
                          value: '$outOfStock',
                          icon: Icons.remove_shopping_cart_outlined,
                          highlight: outOfStock > 0,
                          onTap: () => onNavigate('inventory'),
                        ),
                        _KpiCard(
                          title: 'Expired (Action Needed)',
                          value: '$expiredCount',
                          icon: Icons.warning_amber_rounded,
                          highlight: expiredCount > 0,
                          onTap: () => onNavigate('batches'),
                        ),
                        _KpiCard(
                          title: 'Expiring ≤ 30 Days',
                          value: '$exp30',
                          icon: Icons.schedule,
                          highlight: exp30 > 0,
                          onTap: () => onNavigate('batches'),
                        ),
                        _KpiCard(
                          title: 'Expiring ≤ 90 Days',
                          value: '$exp90',
                          icon: Icons.calendar_month,
                          onTap: () => onNavigate('batches'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quick Actions',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => onNavigate('pos'),
                                  icon: const Icon(Icons.qr_code_scanner),
                                  label: const Text('New Barcode Sale'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => onNavigate('batches'),
                                  icon: const Icon(Icons.add_box_outlined),
                                  label: const Text('Add Batch Stock'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => onNavigate('import'),
                                  icon: const Icon(Icons.upload_file),
                                  label: const Text('Import POS CSV/Excel'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => onNavigate('snapshot'),
                                  icon: const Icon(Icons.publish),
                                  label: const Text('Publish Stock & QR'),
                                ),
                                if (user.isAdmin)
                                  OutlinedButton.icon(
                                    onPressed: () => onNavigate('reports'),
                                    icon: const Icon(Icons.analytics_outlined),
                                    label: const Text('Monthly Revenue & Backup'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'UP Circular FSDA/OC/2026-27/3208 Status',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                complianceReady
                                    ? Icons.check_circle
                                    : Icons.error_outline,
                                color: complianceReady
                                    ? Colors.green
                                    : Theme.of(context).colorScheme.error,
                              ),
                              title: Text(
                                complianceReady
                                    ? 'Pharmacy licence & pharmacist credentials configured'
                                    : 'Store & licence settings incomplete',
                              ),
                              subtitle: Text(
                                'Mode: ${storeConfig.storeMode.toUpperCase()} • Form 20: ${storeConfig.form20Number.isEmpty ? "—" : storeConfig.form20Number} • UPPC: ${storeConfig.pharmacist.registrationNumber.isEmpty ? "—" : storeConfig.pharmacist.registrationNumber}',
                              ),
                              trailing: user.isAdmin
                                  ? TextButton(
                                      onPressed: () => onNavigate('settings'),
                                      child: const Text('Edit Settings'),
                                    )
                                  : null,
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                meta != null
                                    ? Icons.cloud_done_outlined
                                    : Icons.cloud_off_outlined,
                              ),
                              title: Text(
                                meta != null
                                    ? 'Public stock snapshot v${meta.version} (${meta.totalProducts} products)'
                                    : 'Public stock snapshot has not been published yet',
                              ),
                              subtitle: Text(
                                meta != null
                                    ? 'Last updated: ${Formatters.dateTime(meta.updatedAt)}'
                                    : 'Publish snapshot so customers can search live stock.',
                              ),
                              trailing: TextButton(
                                onPressed: () => onNavigate('snapshot'),
                                child: const Text('Manage Snapshot'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final bool highlight;
  final VoidCallback onTap;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 210,
      child: Card(
        color: highlight ? scheme.errorContainer.withValues(alpha: 0.45) : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  color: highlight ? scheme.error : scheme.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
