import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../services/inventory_service.dart';
import 'inventory_screen.dart';

class BatchesExpiryScreen extends StatefulWidget {
  final AppUser user;

  const BatchesExpiryScreen({super.key, required this.user});

  @override
  State<BatchesExpiryScreen> createState() => _BatchesExpiryScreenState();
}

class _BatchesExpiryScreenState extends State<BatchesExpiryScreen> {
  final _inventoryService = InventoryService();
  String _filter = 'alerts'; // 'alerts' | 'expired' | '30' | '60' | '90' | 'all'

  Future<void> _writeOffExpired(InventoryBatch batch) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Write Off Expired Batch?'),
        content: Text(
          'This will set batch ${batch.batchNumber} (${batch.quantity} units) to expired with 0 sellable units and log an immutable audit entry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Write Off'),
          ),
        ],
      ),
    );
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

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Adjust Stock — $productName (${batch.batchNumber})'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'New Unit Quantity'),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  return n == null || n < 0 ? 'Enter non-negative integer' : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'Reason (for audit log) *'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Reason is required' : null,
              ),
            ],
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
              }
            },
            child: const Text('Apply Adjustment'),
          ),
        ],
      ),
    );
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
        const SnackBar(content: Text('Create a product first before adding a batch.')),
      );
      return;
    }
    Product selected = products.first;
    final picked = await showDialog<Product>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: const Text('Select Product for New Batch'),
          content: DropdownButtonFormField<Product>(
            initialValue: selected,
            items: products
                .map((p) => DropdownMenuItem(value: p, child: Text(p.name)))
                .toList(),
            onChanged: (v) {
              if (v != null) setInner(() => selected = v);
            },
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return StreamBuilder<List<Product>>(
      stream: _inventoryService.streamProducts(),
      builder: (context, prodSnap) {
        final products = prodSnap.data ?? const <Product>[];
        final productMap = {for (final p in products) p.id: p};

        return StreamBuilder<List<InventoryBatch>>(
          stream: _inventoryService.streamAllBatches(),
          builder: (context, batchSnap) {
            if (!batchSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final batches = batchSnap.data!.where((b) {
              final bucket = b.expiryBucketAt(now);
              return switch (_filter) {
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
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('All Expiry Alerts (≤90d)'),
                        selected: _filter == 'alerts',
                        onSelected: (_) => setState(() => _filter = 'alerts'),
                      ),
                      ChoiceChip(
                        label: const Text('Expired'),
                        selected: _filter == 'expired',
                        onSelected: (_) => setState(() => _filter = 'expired'),
                      ),
                      ChoiceChip(
                        label: const Text('≤ 30 Days'),
                        selected: _filter == '30',
                        onSelected: (_) => setState(() => _filter = '30'),
                      ),
                      ChoiceChip(
                        label: const Text('31–60 Days'),
                        selected: _filter == '60',
                        onSelected: (_) => setState(() => _filter = '60'),
                      ),
                      ChoiceChip(
                        label: const Text('61–90 Days'),
                        selected: _filter == '90',
                        onSelected: (_) => setState(() => _filter = '90'),
                      ),
                      ChoiceChip(
                        label: const Text('All Batches'),
                        selected: _filter == 'all',
                        onSelected: (_) => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: () => _pickProductAndAddBatch(products),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Batch'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: batches.isEmpty
                      ? const Center(
                          child: Text('No batches match the selected filter.'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: batches.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final b = batches[idx];
                            final pName = productMap[b.productId]?.name ?? b.productId;
                            final bucket = b.expiryBucketAt(now);
                            final bucketLabel = switch (bucket) {
                              ExpiryBucket.expired => 'EXPIRED',
                              ExpiryBucket.days30 => '≤ 30 Days',
                              ExpiryBucket.days60 => '31–60 Days',
                              ExpiryBucket.days90 => '61–90 Days',
                              ExpiryBucket.safe => 'Healthy',
                            };

                            return Card(
                              child: ListTile(
                                title: Text('$pName — Batch ${b.batchNumber}'),
                                subtitle: Text(
                                  'Expiry: ${Formatters.dateOnly(b.expiryDate)} ($bucketLabel) • Qty: ${b.quantity} • Status: ${b.status}',
                                ),
                                trailing: Wrap(
                                  spacing: 8,
                                  children: [
                                    if (bucket == ExpiryBucket.expired &&
                                        b.status == 'active' &&
                                        b.quantity > 0)
                                      FilledButton.tonal(
                                        onPressed: () => _writeOffExpired(b),
                                        child: const Text('Write Off'),
                                      ),
                                    OutlinedButton(
                                      onPressed: () => _adjustBatch(b, pName),
                                      child: const Text('Adjust Qty'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
