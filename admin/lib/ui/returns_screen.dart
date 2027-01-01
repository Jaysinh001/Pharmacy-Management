import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../services/returns_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class ReturnsScreen extends StatefulWidget {
  final AppUser user;
  final AdminDataStore dataStore;

  const ReturnsScreen({
    super.key,
    required this.user,
    required this.dataStore,
  });

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _returnsService = ReturnsService();
  final _formKey = GlobalKey<FormState>();
  final _shakeCtrl = SoftShakeController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _reasonCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '0');

  String _returnType = 'customer_return';
  bool _restock = true;
  String? _selectedProductId;
  String? _selectedBatchId;
  String _historyQuery = '';

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<bool> _submit(InventoryBatch? batch) async {
    if (!(_formKey.currentState?.validate() ?? false) || batch == null) {
      _shakeCtrl.shake();
      return false;
    }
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
          const SnackBar(
              content: Text('Return recorded and stock/audit updated.')),
        );
      }
      return true;
    } catch (e) {
      _shakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Return failed: $e')),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        final products = store.products;
        final productMap = store.productById;
        final allBatches = store.batches;
        final productBatches = _selectedProductId == null
            ? const <InventoryBatch>[]
            : allBatches
                .where((b) => b.productId == _selectedProductId)
                .toList();

        InventoryBatch? activeBatch;
        if (_selectedBatchId != null) {
          final found =
              productBatches.where((b) => b.id == _selectedBatchId);
          if (found.isNotEmpty) activeBatch = found.first;
        }

        final list = store.recentReturns.where((r) {
          if (_historyQuery.trim().isEmpty) return true;
          final q = _historyQuery.trim().toLowerCase();
          final pName = (productMap[r.productId]?.name ?? '').toLowerCase();
          return pName.contains(q) ||
              r.batchNumber.toLowerCase().contains(q) ||
              r.reason.toLowerCase().contains(q);
        }).toList();

        return ShrinkingHeadlineScaffold(
          title: 'Returns',
          subtitle:
              'Process customer refunds and supplier batch returns with atomic audit logging',
          body: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;

              final formPane = SoftShake(
                controller: _shakeCtrl,
                child: GrowingCard(
                  animateEntrance: false,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DrawnUnderline(
                          child: Text(
                            'New Return Entry',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlidingTabBar<String>(
                          expand: true,
                          selectedValue: _returnType,
                          onChanged: (v) => setState(() => _returnType = v),
                          items: const [
                            GlidingTabItem(
                              value: 'customer_return',
                              label: 'Customer Return',
                            ),
                            GlidingTabItem(
                              value: 'supplier_return',
                              label: 'Supplier Return',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _selectedProductId,
                          decoration: const InputDecoration(
                              labelText: 'Medicine Product *'),
                          items: products
                              .map((p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(p.name,
                                      overflow: TextOverflow.ellipsis)))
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
                          isExpanded: true,
                          initialValue: _selectedBatchId,
                          decoration:
                              const InputDecoration(labelText: 'Batch *'),
                          items: productBatches
                              .map((b) => DropdownMenuItem(
                                    value: b.id,
                                    child: Text(
                                      '${b.batchNumber} (Exp ${Formatters.dateOnly(b.expiryDate)}, Qty ${b.quantity}, ${b.status})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _selectedBatchId = v),
                          validator: (v) =>
                              v == null ? 'Select a batch' : null,
                        ),
                        const SizedBox(height: 10),
                        ResponsiveFieldRow(
                          breakpoint: 400,
                          first: TextFormField(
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
                          second: TextFormField(
                            controller: _amountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'Refund / Credit (₹)'),
                          ),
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
                              'Restock units back to sellable batch (unopened & non-expired)',
                              style: TextStyle(fontSize: 13.5),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        const SizedBox(height: 12),
                        TickActionButton(
                          label: 'Submit Return',
                          loadingLabel: 'Processing…',
                          successLabel: 'Recorded',
                          icon: Icons.assignment_turned_in_outlined,
                          onPressed: () => _submit(activeBatch),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              final historyPane = !store.returnsReady
                  ? const GreyShapesSkeleton(rows: 4)
                  : GrowingCard(
                      animateEntrance: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(
                            title: 'Recent Returns Log',
                            subtitle: '${list.length} record(s)',
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            decoration: const InputDecoration(
                              hintText:
                                  'Search returns by medicine, batch or reason',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                            onChanged: (v) =>
                                setState(() => _historyQuery = v),
                          ),
                          const SizedBox(height: 14),
                          if (list.isEmpty)
                            GreyShapesBackdrop(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Center(
                                  child: Text(
                                    'No returns recorded yet.',
                                    style:
                                        TextStyle(color: tokens.inkSecondary),
                                  ),
                                ),
                              ),
                            )
                          else
                            Column(
                              children: [
                                for (var i = 0; i < list.length; i++) ...[
                                  if (i > 0) const Divider(),
                                  Builder(builder: (context) {
                                    final r = list[i];
                                    final pName =
                                        productMap[r.productId]?.name ??
                                            r.productId;
                                    final isCust =
                                        r.returnType == 'customer_return';
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        pName,
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    StatusPill(
                                                      label: isCust
                                                          ? 'Customer'
                                                          : 'Supplier',
                                                      tone: isCust
                                                          ? StatusTone.info
                                                          : StatusTone.warning,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'Batch ${r.batchNumber} • ${r.qty} units • Restocked: ${r.restocked ? "Yes" : "No"} • ${r.reason} • ${Formatters.dateTime(r.createdAt)}',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    color: tokens.inkSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            Formatters.currency(
                                                r.refundOrCreditAmount),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ],
                            ),
                        ],
                      ),
                    );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: formPane),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: historyPane),
                  ],
                );
              }
              return Column(
                children: [
                  formPane,
                  const SizedBox(height: 16),
                  historyPane,
                ],
              );
            },
          ),
        );
      },
    );
  }
}
