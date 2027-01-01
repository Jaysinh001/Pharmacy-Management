import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/return_record.dart';
import '../services/inventory_service.dart';
import '../services/returns_service.dart';

class ReturnsScreen extends StatefulWidget {
  final AppUser user;

  const ReturnsScreen({super.key, required this.user});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _inventoryService = InventoryService();
  final _returnsService = ReturnsService();
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController(text: '1');
  final _reasonCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '0');

  String _returnType = 'customer_return';
  bool _restock = true;
  String? _selectedProductId;
  String? _selectedBatchId;
  bool _submitting = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(InventoryBatch batch) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await _returnsService.processReturn(
        returnType: _returnType,
        batch: batch,
        qty: int.parse(_qtyCtrl.text.trim()),
        restock: _returnType == 'customer_return' ? _restock : false,
        reason: _reasonCtrl.text.trim(),
        refundOrCreditAmount: double.tryParse(_amountCtrl.text.trim()) ?? 0.0,
        actor: widget.user,
      );
      _reasonCtrl.clear();
      _qtyCtrl.text = '1';
      _amountCtrl.text = '0';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Return recorded and stock/audit updated.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Return failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Product>>(
      stream: _inventoryService.streamProducts(),
      builder: (context, prodSnap) {
        final products = prodSnap.data ?? const <Product>[];
        final productMap = {for (final p in products) p.id: p};

        return StreamBuilder<List<InventoryBatch>>(
          stream: _inventoryService.streamAllBatches(),
          builder: (context, batchSnap) {
            final allBatches = batchSnap.data ?? const <InventoryBatch>[];
            final productBatches = _selectedProductId == null
                ? const <InventoryBatch>[]
                : allBatches
                    .where((b) => b.productId == _selectedProductId)
                    .toList();

            InventoryBatch? activeBatch;
            if (_selectedBatchId != null) {
              final found = productBatches.where((b) => b.id == _selectedBatchId);
              if (found.isNotEmpty) activeBatch = found.first;
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Record Customer / Supplier Return',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'customer_return',
                                label: Text('Customer Return'),
                              ),
                              ButtonSegment(
                                value: 'supplier_return',
                                label: Text('Supplier Return'),
                              ),
                            ],
                            selected: {_returnType},
                            onSelectionChanged: (v) =>
                                setState(() => _returnType = v.first),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedProductId,
                            decoration: const InputDecoration(labelText: 'Product *'),
                            items: products
                                .map((p) => DropdownMenuItem(
                                    value: p.id, child: Text(p.name)))
                                .toList(),
                            onChanged: (v) => setState(() {
                              _selectedProductId = v;
                              _selectedBatchId = null;
                            }),
                            validator: (v) =>
                                v == null ? 'Select a product' : null,
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedBatchId,
                            decoration: const InputDecoration(labelText: 'Batch *'),
                            items: productBatches
                                .map((b) => DropdownMenuItem(
                                      value: b.id,
                                      child: Text(
                                          '${b.batchNumber} (Exp ${Formatters.dateOnly(b.expiryDate)}, Qty ${b.quantity}, ${b.status})'),
                                    ))
                                .toList(),
                            onChanged: (v) => setState(() => _selectedBatchId = v),
                            validator: (v) =>
                                v == null ? 'Select a batch' : null,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _qtyCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      const InputDecoration(labelText: 'Quantity *'),
                                  validator: (v) {
                                    final n = int.tryParse(v?.trim() ?? '');
                                    return n == null || n <= 0
                                        ? 'Enter positive integer'
                                        : null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _amountCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: const InputDecoration(
                                      labelText: 'Refund / Credit (₹)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _reasonCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Reason (required for audit) *'),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Reason is required'
                                : null,
                          ),
                          if (_returnType == 'customer_return')
                            SwitchListTile(
                              value: _restock,
                              onChanged: (v) => setState(() => _restock = v),
                              title: const Text(
                                  'Restock units back to sellable batch (unopened & non-expired)'),
                              contentPadding: EdgeInsets.zero,
                            ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _submitting || activeBatch == null
                                ? null
                                : () => _submit(activeBatch!),
                            icon: const Icon(Icons.assignment_turned_in_outlined),
                            label: Text(
                                _submitting ? 'Processing…' : 'Submit Return'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Recent Returns',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<ReturnRecord>>(
                  stream: _returnsService.streamRecentReturns(),
                  builder: (context, retSnap) {
                    if (!retSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final list = retSnap.data!;
                    if (list.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No returns recorded yet.'),
                        ),
                      );
                    }
                    return Column(
                      children: list.map((r) {
                        final pName = productMap[r.productId]?.name ?? r.productId;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                                '$pName — ${r.returnType == "customer_return" ? "Customer Return" : "Supplier Return"} (${r.qty} units)'),
                            subtitle: Text(
                                'Batch ${r.batchNumber} • Restocked: ${r.restocked ? "Yes" : "No"} • ${r.reason} • ${Formatters.dateTime(r.createdAt)}'),
                            trailing: Text(
                              Formatters.currency(r.refundOrCreditAmount),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}
