import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import '../services/inventory_service.dart';

class InventoryScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;

  const InventoryScreen({
    super.key,
    required this.user,
    required this.storeConfig,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _inventoryService = InventoryService();
  String _query = '';
  bool _onlyOutOfStock = false;

  Future<void> _openProductDialog({Product? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ProductFormDialog(
        existing: existing,
        isHospitalMode: widget.storeConfig.isHospitalMode,
        inventoryService: _inventoryService,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Product created.' : 'Product updated.',
          ),
        ),
      );
    }
  }

  Future<void> _openBatchesDialog(Product product) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ProductBatchesDialog(
        product: product,
        actor: widget.user,
        inventoryService: _inventoryService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 360,
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search products by name, generic, brand, barcode',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              FilterChip(
                label: const Text('Out of Stock Only'),
                selected: _onlyOutOfStock,
                onSelected: (v) => setState(() => _onlyOutOfStock = v),
              ),
              FilledButton.icon(
                onPressed: () => _openProductDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add Product'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder<List<Product>>(
            stream: _inventoryService.streamProducts(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('Error loading products: ${snap.error}'));
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final filtered = snap.data!.where((p) {
                if (_onlyOutOfStock && p.totalSellableStock > 0) return false;
                return p.matchesQuery(_query);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text('No matching products found.'));
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final p = filtered[index];
                  return Card(
                    child: ListTile(
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              p.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (p.requiresPrescription)
                            const Chip(
                              label: Text('Rx', style: TextStyle(fontSize: 11)),
                              visualDensity: VisualDensity.compact,
                            ),
                          if (!p.isActive)
                            const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Chip(
                                label: Text('Inactive', style: TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        [
                          if (p.genericName.isNotEmpty) p.genericName,
                          if (p.manufacturer.isNotEmpty) p.manufacturer,
                          if (p.packSize.isNotEmpty) p.packSize,
                          if (p.primaryBarcode.isNotEmpty) 'Barcode: ${p.primaryBarcode}',
                          'PTR ${Formatters.currency(p.defaultPtr)} / PTC ${Formatters.currency(p.defaultPtc)}',
                        ].join(' • '),
                      ),
                      trailing: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            label: Text(
                              p.totalSellableStock > 0
                                  ? '${p.totalSellableStock} units'
                                  : 'Out of Stock',
                            ),
                            backgroundColor: p.totalSellableStock > 0
                                ? Colors.green.withValues(alpha: 0.14)
                                : Colors.red.withValues(alpha: 0.14),
                          ),
                          OutlinedButton(
                            onPressed: () => _openBatchesDialog(p),
                            child: const Text('Batches'),
                          ),
                          IconButton(
                            tooltip: 'Edit Product',
                            onPressed: () => _openProductDialog(existing: p),
                            icon: const Icon(Icons.edit_outlined),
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

class _ProductFormDialog extends StatefulWidget {
  final Product? existing;
  final bool isHospitalMode;
  final InventoryService inventoryService;

  const _ProductFormDialog({
    required this.existing,
    required this.isHospitalMode,
    required this.inventoryService,
  });

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _genericCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _mfgCtrl;
  late final TextEditingController _catCtrl;
  late final TextEditingController _packCtrl;
  late final TextEditingController _compCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _ptrCtrl;
  late final TextEditingController _ptcCtrl;
  late bool _requiresRx;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _genericCtrl = TextEditingController(text: p?.genericName ?? '');
    _brandCtrl = TextEditingController(text: p?.brandName ?? '');
    _mfgCtrl = TextEditingController(text: p?.manufacturer ?? '');
    _catCtrl = TextEditingController(text: p?.category ?? '');
    _packCtrl = TextEditingController(text: p?.packSize ?? '');
    _compCtrl = TextEditingController(text: p?.composition ?? '');
    _barcodeCtrl = TextEditingController(text: p?.barcodes.join(', ') ?? '');
    _ptrCtrl = TextEditingController(
        text: p != null && p.defaultPtr > 0 ? p.defaultPtr.toString() : '');
    _ptcCtrl = TextEditingController(
        text: p != null && p.defaultPtc > 0 ? p.defaultPtc.toString() : '');
    _requiresRx = p?.requiresPrescription ?? false;
    _isActive = p?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _genericCtrl.dispose();
    _brandCtrl.dispose();
    _mfgCtrl.dispose();
    _catCtrl.dispose();
    _packCtrl.dispose();
    _compCtrl.dispose();
    _barcodeCtrl.dispose();
    _ptrCtrl.dispose();
    _ptcCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final barcodes = _barcodeCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final ptr = double.tryParse(_ptrCtrl.text.trim()) ?? 0.0;
      final ptc = double.tryParse(_ptcCtrl.text.trim()) ?? 0.0;
      final now = DateTime.now();

      final product = Product(
        id: widget.existing?.id ?? '',
        name: _nameCtrl.text.trim(),
        genericName: _genericCtrl.text.trim(),
        brandName: _brandCtrl.text.trim(),
        manufacturer: _mfgCtrl.text.trim(),
        category: _catCtrl.text.trim(),
        packSize: _packCtrl.text.trim(),
        composition: _compCtrl.text.trim(),
        barcodes: barcodes,
        requiresPrescription: _requiresRx,
        defaultPtr: ptr,
        defaultPtc: ptc,
        totalSellableStock: widget.existing?.totalSellableStock ?? 0,
        isActive: _isActive,
        searchKeywords: '',
        createdAt: widget.existing?.createdAt ?? now,
        updatedAt: now,
      );

      await widget.inventoryService.saveProduct(
        product: product,
        isCreate: widget.existing == null,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hosp = widget.isHospitalMode;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add Medicine Product' : 'Edit Medicine Product'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hosp)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Hospital mode active: Generic Name, Brand Name, Manufacturer, PTR, and PTC are mandatory (UP Circular FSDA/OC/2026-27/3208).',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name *'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Product name is required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _genericCtrl,
                  decoration: InputDecoration(
                    labelText: hosp ? 'Generic Name *' : 'Generic Name',
                  ),
                  validator: (v) => hosp && (v == null || v.trim().isEmpty)
                      ? 'Required in hospital mode'
                      : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _brandCtrl,
                        decoration: InputDecoration(
                          labelText: hosp ? 'Brand Name *' : 'Brand Name',
                        ),
                        validator: (v) => hosp && (v == null || v.trim().isEmpty)
                            ? 'Required in hospital mode'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _mfgCtrl,
                        decoration: InputDecoration(
                          labelText: hosp ? 'Manufacturer *' : 'Manufacturer',
                        ),
                        validator: (v) => hosp && (v == null || v.trim().isEmpty)
                            ? 'Required in hospital mode'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _catCtrl,
                        decoration: const InputDecoration(labelText: 'Category'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _packCtrl,
                        decoration: const InputDecoration(labelText: 'Pack Size / Form'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _compCtrl,
                  decoration: const InputDecoration(labelText: 'Composition'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _barcodeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Barcode(s) (comma-separated for multiple)',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ptrCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: hosp ? 'Default PTR (₹) *' : 'Default PTR (₹)',
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (hosp && raw.isEmpty) return 'Required in hospital mode';
                          if (raw.isNotEmpty && (double.tryParse(raw) ?? -1) < 0) {
                            return 'Must be >= 0';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _ptcCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: hosp ? 'Default PTC (₹) *' : 'Default PTC (₹)',
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (hosp && raw.isEmpty) return 'Required in hospital mode';
                          if (raw.isNotEmpty && (double.tryParse(raw) ?? -1) < 0) {
                            return 'Must be >= 0';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: _requiresRx,
                  onChanged: (v) => setState(() => _requiresRx = v),
                  title: const Text('Requires Prescription (Rx)'),
                  contentPadding: EdgeInsets.zero,
                ),
                SwitchListTile(
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                  title: const Text('Active in Catalog'),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save Product'),
        ),
      ],
    );
  }
}

class _ProductBatchesDialog extends StatefulWidget {
  final Product product;
  final AppUser actor;
  final InventoryService inventoryService;

  const _ProductBatchesDialog({
    required this.product,
    required this.actor,
    required this.inventoryService,
  });

  @override
  State<_ProductBatchesDialog> createState() => _ProductBatchesDialogState();
}

class _ProductBatchesDialogState extends State<_ProductBatchesDialog> {
  late Future<List<InventoryBatch>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.inventoryService.fetchProductBatches(widget.product.id);
  }

  void _reload() {
    setState(() {
      _future = widget.inventoryService.fetchProductBatches(widget.product.id);
    });
  }

  Future<void> _addBatch() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => AddBatchDialog(
        product: widget.product,
        actor: widget.actor,
        inventoryService: widget.inventoryService,
      ),
    );
    if (added == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Batches — ${widget.product.name}'),
      content: SizedBox(
        width: 580,
        height: 380,
        child: FutureBuilder<List<InventoryBatch>>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final batches = snap.data!;
            if (batches.isEmpty) {
              return const Center(
                child: Text('No batches recorded for this product yet.'),
              );
            }
            final now = DateTime.now();
            return ListView.separated(
              itemCount: batches.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final b = batches[i];
                final expired = b.isExpiredAt(now);
                return ListTile(
                  title: Text('Batch ${b.batchNumber} (${b.status})'),
                  subtitle: Text(
                    'Expiry: ${Formatters.dateOnly(b.expiryDate)} • PTC ${Formatters.currency(b.ptc)} • Supplier: ${b.supplierName.isEmpty ? "—" : b.supplierName}',
                  ),
                  trailing: Text(
                    '${b.quantity} units${expired ? " (EXPIRED)" : ""}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: expired ? Theme.of(context).colorScheme.error : null,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: _addBatch,
          icon: const Icon(Icons.add),
          label: const Text('Add Batch'),
        ),
      ],
    );
  }
}

class AddBatchDialog extends StatefulWidget {
  final Product product;
  final AppUser actor;
  final InventoryService inventoryService;

  const AddBatchDialog({
    super.key,
    required this.product,
    required this.actor,
    required this.inventoryService,
  });

  @override
  State<AddBatchDialog> createState() => _AddBatchDialogState();
}

class _AddBatchDialogState extends State<AddBatchDialog> {
  final _formKey = GlobalKey<FormState>();
  final _batchNoCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _purchaseCtrl = TextEditingController();
  late final TextEditingController _ptrCtrl;
  late final TextEditingController _ptcCtrl;
  final _supplierCtrl = TextEditingController();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ptrCtrl = TextEditingController(text: widget.product.defaultPtr.toString());
    _ptcCtrl = TextEditingController(text: widget.product.defaultPtc.toString());
  }

  @override
  void dispose() {
    _batchNoCtrl.dispose();
    _qtyCtrl.dispose();
    _purchaseCtrl.dispose();
    _ptrCtrl.dispose();
    _ptcCtrl.dispose();
    _supplierCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() => _expiryDate = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final batch = InventoryBatch(
        id: '',
        productId: widget.product.id,
        batchNumber: _batchNoCtrl.text.trim(),
        expiryDate: _expiryDate,
        quantity: int.parse(_qtyCtrl.text.trim()),
        purchasePrice: double.tryParse(_purchaseCtrl.text.trim()) ?? 0.0,
        ptr: double.tryParse(_ptrCtrl.text.trim()) ?? widget.product.defaultPtr,
        ptc: double.tryParse(_ptcCtrl.text.trim()) ?? widget.product.defaultPtc,
        supplierName: _supplierCtrl.text.trim(),
        status: 'active',
        createdAt: now,
        updatedAt: now,
      );
      await widget.inventoryService.addBatch(batch: batch, actor: widget.actor);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add Batch — ${widget.product.name}'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                TextFormField(
                  controller: _batchNoCtrl,
                  decoration: const InputDecoration(labelText: 'Batch Number *'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Batch number required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Unit Quantity *'),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    return n == null || n <= 0 ? 'Enter positive integer' : null;
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Expiry Date'),
                  subtitle: Text(Formatters.dateOnly(_expiryDate)),
                  trailing: OutlinedButton(
                    onPressed: _pickExpiry,
                    child: const Text('Pick Date'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ptrCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'PTR (₹)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _ptcCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'PTC (₹)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _purchaseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Purchase Price (₹)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _supplierCtrl,
                        decoration: const InputDecoration(labelText: 'Supplier Name'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save Batch'),
        ),
      ],
    );
  }
}
