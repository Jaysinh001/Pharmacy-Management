import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/file_downloader.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import '../services/inventory_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

enum _InventoryFilter { all, inStock, lowStock, outOfStock, rxOnly, inactive }

enum _InventorySort { nameAsc, stockAsc, stockDesc, ptcDesc }

class InventoryScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;

  const InventoryScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.dataStore,
  });

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _inventoryService = InventoryService();
  String _query = '';
  String _selectedCategory = '';
  _InventoryFilter _filter = _InventoryFilter.all;
  _InventorySort _sort = _InventorySort.nameAsc;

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

  void _openBatchesCurtain(Product product) {
    showCurtainSheet(
      context: context,
      title: product.name,
      subtitle: [
        if (product.genericName.isNotEmpty) product.genericName,
        if (product.packSize.isNotEmpty) product.packSize,
      ].join(' • '),
      width: 520,
      builder: (ctx) => _ProductBatchesCurtainBody(
        product: product,
        actor: widget.user,
        inventoryService: _inventoryService,
      ),
    );
  }

  Future<bool> _exportReorderCsv(List<Product> products) async {
    final lowItems = products
        .where((p) => p.isActive && p.totalSellableStock <= 10)
        .toList()
      ..sort((a, b) => a.totalSellableStock.compareTo(b.totalSellableStock));
    final buf = StringBuffer();
    buf.writeln(
        'Name,Generic,Manufacturer,Category,Pack,CurrentStock,SuggestedMinOrder,PTC');
    for (final p in lowItems) {
      final suggested = (30 - p.totalSellableStock).clamp(10, 100);
      buf.writeln([
        p.name,
        p.genericName,
        p.manufacturer,
        p.category,
        p.packSize,
        p.totalSellableStock,
        suggested,
        p.defaultPtc.toStringAsFixed(2),
      ].map(Formatters.csvCell).join(','));
    }
    await downloadTextFile(
      filename: 'reorder-list-${DateTime.now().millisecondsSinceEpoch}.csv',
      content: buf.toString(),
      mimeType: 'text/csv;charset=utf-8',
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final screenW = MediaQuery.sizeOf(context).width;
    final hPad = screenW < 620 ? 16.0 : 24.0;
    final compactRows = screenW < 920;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        final all = store.products;
        final categories = all
            .map((p) => p.category.trim())
            .where((c) => c.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        final activeCount = all.where((p) => p.isActive).length;
        final lowCount = all
            .where((p) =>
                p.isActive &&
                p.totalSellableStock > 0 &&
                p.totalSellableStock <= 10)
            .length;
        final outCount =
            all.where((p) => p.isActive && p.totalSellableStock <= 0).length;
        final rxCount = all.where((p) => p.requiresPrescription).length;

        final filtered = all.where((p) {
          if (_selectedCategory.isNotEmpty &&
              p.category.trim() != _selectedCategory) {
            return false;
          }
          final passFilter = switch (_filter) {
            _InventoryFilter.all => true,
            _InventoryFilter.inStock => p.isActive && p.totalSellableStock > 10,
            _InventoryFilter.lowStock =>
              p.isActive &&
                  p.totalSellableStock > 0 &&
                  p.totalSellableStock <= 10,
            _InventoryFilter.outOfStock =>
              p.isActive && p.totalSellableStock <= 0,
            _InventoryFilter.rxOnly => p.requiresPrescription,
            _InventoryFilter.inactive => !p.isActive,
          };
          if (!passFilter) return false;
          return p.matchesQuery(_query);
        }).toList();

        filtered.sort((a, b) => switch (_sort) {
              _InventorySort.nameAsc =>
                a.name.toLowerCase().compareTo(b.name.toLowerCase()),
              _InventorySort.stockAsc =>
                a.totalSellableStock.compareTo(b.totalSellableStock),
              _InventorySort.stockDesc =>
                b.totalSellableStock.compareTo(a.totalSellableStock),
              _InventorySort.ptcDesc => b.defaultPtc.compareTo(a.defaultPtc),
            });

        return ShrinkingHeadlineScaffold(
          title: 'Inventory',
          subtitle:
              '$activeCount active medicines • $lowCount low stock • $outCount out of stock',
          actions: [
            TickActionButton(
              outlined: true,
              icon: Icons.download_outlined,
              label: 'Reorder CSV',
              successLabel: 'Exported',
              onPressed: (lowCount + outCount) == 0
                  ? null
                  : () => _exportReorderCsv(all),
            ),
            FilledButton.icon(
              onPressed: () => _openProductDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Medicine'),
            ),
          ],
          slivers: [
            if (store.productsError != null)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 24),
                sliver: SliverToBoxAdapter(
                  child: GrowingCard(
                    animateEntrance: false,
                    highlight: true,
                    child: Text('Error loading products: ${store.productsError}'),
                  ),
                ),
              )
            else if (!store.productsReady)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 24),
                sliver: const SliverToBoxAdapter(
                  child: GreyShapesSkeleton(rows: 6),
                ),
              )
            else ...[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 16),
                sliver: SliverToBoxAdapter(
                  child: GrowingCard(
                    animateEntrance: false,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final w = constraints.maxWidth;
                            final searchW = w < 540 ? w : 320.0;
                            final dropW = w < 540
                                ? (w >= 380 ? (w - 12) / 2 : w)
                                : 185.0;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: searchW,
                                  child: TextField(
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Search name, generic, brand, manufacturer or barcode',
                                      prefixIcon: Icon(Icons.search_rounded),
                                    ),
                                    onChanged: (v) =>
                                        setState(() => _query = v),
                                  ),
                                ),
                                SizedBox(
                                  width: dropW,
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    initialValue:
                                        categories.contains(_selectedCategory)
                                            ? _selectedCategory
                                            : '',
                                    decoration: const InputDecoration(
                                        labelText: 'Category'),
                                    items: [
                                      const DropdownMenuItem(
                                        value: '',
                                        child: Text('All Categories'),
                                      ),
                                      for (final c in categories)
                                        DropdownMenuItem(
                                          value: c,
                                          child: Text(c,
                                              overflow: TextOverflow.ellipsis),
                                        ),
                                    ],
                                    onChanged: (v) => setState(
                                        () => _selectedCategory = v ?? ''),
                                  ),
                                ),
                                SizedBox(
                                  width: dropW,
                                  child:
                                      DropdownButtonFormField<_InventorySort>(
                                    isExpanded: true,
                                    initialValue: _sort,
                                    decoration: const InputDecoration(
                                        labelText: 'Sort By'),
                                    items: const [
                                      DropdownMenuItem(
                                        value: _InventorySort.nameAsc,
                                        child: Text('Name (A–Z)'),
                                      ),
                                      DropdownMenuItem(
                                        value: _InventorySort.stockAsc,
                                        child: Text('Stock (Low → High)'),
                                      ),
                                      DropdownMenuItem(
                                        value: _InventorySort.stockDesc,
                                        child: Text('Stock (High → Low)'),
                                      ),
                                      DropdownMenuItem(
                                        value: _InventorySort.ptcDesc,
                                        child: Text('PTC (High → Low)'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _sort = v);
                                      }
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        GlidingTabBar<_InventoryFilter>(
                          selectedValue: _filter,
                          onChanged: (v) => setState(() => _filter = v),
                          items: [
                            GlidingTabItem(
                              value: _InventoryFilter.all,
                              label: 'All',
                              badgeCount: all.length,
                            ),
                            const GlidingTabItem(
                              value: _InventoryFilter.inStock,
                              label: 'In Stock',
                            ),
                            GlidingTabItem(
                              value: _InventoryFilter.lowStock,
                              label: 'Low',
                              badgeCount: lowCount,
                            ),
                            GlidingTabItem(
                              value: _InventoryFilter.outOfStock,
                              label: 'Out',
                              badgeCount: outCount,
                            ),
                            GlidingTabItem(
                              value: _InventoryFilter.rxOnly,
                              label: 'Rx Only',
                              badgeCount: rxCount,
                            ),
                            const GlidingTabItem(
                              value: _InventoryFilter.inactive,
                              label: 'Inactive',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (filtered.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
                  sliver: SliverToBoxAdapter(
                    child: GreyShapesBackdrop(
                      child: Padding(
                        padding: const EdgeInsets.all(36),
                        child: Column(
                          children: [
                            Icon(Icons.medication_outlined,
                                size: 44, color: tokens.inkMuted),
                            const SizedBox(height: 10),
                            const Text(
                              'No Matching Medicines',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try clearing your search or category filter, or add a new medicine product.',
                              style: TextStyle(color: tokens.inkSecondary),
                            ),
                          ],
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
                      child: _InventoryProductCard(
                        product: filtered[i],
                        compact: compactRows,
                        primaryColor: scheme.primary,
                        onBatches: () => _openBatchesCurtain(filtered[i]),
                        onEdit: () => _openProductDialog(existing: filtered[i]),
                        onQuickAddBatch: () async {
                          await showDialog<bool>(
                            context: context,
                            builder: (_) => AddBatchDialog(
                              product: filtered[i],
                              actor: widget.user,
                              inventoryService: _inventoryService,
                            ),
                          );
                        },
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

class _InventoryProductCard extends StatelessWidget {
  final Product product;
  final bool compact;
  final Color primaryColor;
  final VoidCallback onBatches;
  final VoidCallback onEdit;
  final VoidCallback onQuickAddBatch;

  const _InventoryProductCard({
    required this.product,
    required this.compact,
    required this.primaryColor,
    required this.onBatches,
    required this.onEdit,
    required this.onQuickAddBatch,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final p = product;
    final StatusTone stockTone;
    final String stockLabel;
    if (p.totalSellableStock <= 0) {
      stockTone = StatusTone.danger;
      stockLabel = 'Out of Stock';
    } else if (p.totalSellableStock <= 10) {
      stockTone = StatusTone.warning;
      stockLabel = 'Low • ${p.totalSellableStock} units';
    } else {
      stockTone = StatusTone.success;
      stockLabel = 'In stock • ${p.totalSellableStock}';
    }

    final infoHeader = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(Icons.medication_rounded, color: primaryColor, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    p.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  if (p.requiresPrescription)
                    const StatusPill(
                      label: 'Rx',
                      tone: StatusTone.info,
                    ),
                  if (!p.isActive)
                    const StatusPill(
                      label: 'Inactive',
                      tone: StatusTone.neutral,
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                [
                  if (p.genericName.isNotEmpty) p.genericName,
                  if (p.category.isNotEmpty) p.category,
                  if (p.manufacturer.isNotEmpty) p.manufacturer,
                  if (p.packSize.isNotEmpty) p.packSize,
                ].join(' • '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: tokens.inkSecondary),
              ),
            ],
          ),
        ),
      ],
    );

    final actionControls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Formatters.currency(p.defaultPtc),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              'PTC',
              style: TextStyle(fontSize: 11, color: tokens.inkMuted),
            ),
          ],
        ),
        StatusPill(label: stockLabel, tone: stockTone),
        OutlinedButton.icon(
          onPressed: onQuickAddBatch,
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Batch'),
        ),
        OutlinedButton(
          onPressed: onBatches,
          child: const Text('View Batches'),
        ),
        IconButton(
          tooltip: 'Edit Medicine',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, size: 20),
        ),
      ],
    );

    return GrowingCard(
      animateEntrance: false,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      expandedChild: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            if (p.brandName.isNotEmpty)
              _DetailChip(label: 'Brand', value: p.brandName),
            if (p.composition.isNotEmpty)
              _DetailChip(label: 'Composition', value: p.composition),
            if (p.barcodes.isNotEmpty)
              _DetailChip(label: 'Barcodes', value: p.barcodes.join(', ')),
            _DetailChip(label: 'PTR', value: Formatters.currency(p.defaultPtr)),
            _DetailChip(label: 'PTC', value: Formatters.currency(p.defaultPtc)),
          ],
        ),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoHeader,
                const SizedBox(height: 12),
                actionControls,
              ],
            )
          : Row(
              children: [
                Expanded(child: infoHeader),
                const SizedBox(width: 12),
                actionControls,
              ],
            ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final String label;
  final String value;

  const _DetailChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return RichText(
      text: TextSpan(
        style: TextStyle(fontSize: 12.5, color: tokens.inkPrimary),
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(
                color: tokens.inkMuted, fontWeight: FontWeight.w600),
          ),
          TextSpan(text: value),
        ],
      ),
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
  final _shakeCtrl = SoftShakeController();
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
    _shakeCtrl.dispose();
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

  Future<bool> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _shakeCtrl.shake();
      return false;
    }
    setState(() => _error = null);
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
      return true;
    } catch (e) {
      setState(() => _error = e.toString());
      _shakeCtrl.shake();
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hosp = widget.isHospitalMode;
    final tokens = context.pharmacyColors;
    return AlertDialog(
      title: DrawnUnderline(
        child: Text(
          widget.existing == null
              ? 'Add Medicine Product'
              : 'Edit Medicine Product',
        ),
      ),
      content: SoftShake(
        controller: _shakeCtrl,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hosp)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tokens.infoSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Hospital mode active: Generic Name, Brand Name, Manufacturer, PTR, and PTC are mandatory (UP Circular FSDA/OC/2026-27/3208).',
                          style: TextStyle(fontSize: 12, color: tokens.info),
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _error!,
                          style: TextStyle(color: tokens.danger),
                        ),
                      ),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Product Name *'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Product name is required'
                          : null,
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
                    ResponsiveFieldRow(
                      breakpoint: 440,
                      first: TextFormField(
                        controller: _brandCtrl,
                        decoration: InputDecoration(
                          labelText: hosp ? 'Brand Name *' : 'Brand Name',
                        ),
                        validator: (v) =>
                            hosp && (v == null || v.trim().isEmpty)
                                ? 'Required in hospital mode'
                                : null,
                      ),
                      second: TextFormField(
                        controller: _mfgCtrl,
                        decoration: InputDecoration(
                          labelText:
                              hosp ? 'Manufacturer *' : 'Manufacturer',
                        ),
                        validator: (v) =>
                            hosp && (v == null || v.trim().isEmpty)
                                ? 'Required in hospital mode'
                                : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ResponsiveFieldRow(
                      breakpoint: 440,
                      first: TextFormField(
                        controller: _catCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                      ),
                      second: TextFormField(
                        controller: _packCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Pack Size / Form'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _compCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Composition'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _barcodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Barcode(s) (comma-separated for multiple)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    ResponsiveFieldRow(
                      breakpoint: 440,
                      first: TextFormField(
                        controller: _ptrCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText:
                              hosp ? 'Default PTR (₹) *' : 'Default PTR (₹)',
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (hosp && raw.isEmpty) {
                            return 'Required in hospital mode';
                          }
                          if (raw.isNotEmpty &&
                              (double.tryParse(raw) ?? -1) < 0) {
                            return 'Must be >= 0';
                          }
                          return null;
                        },
                      ),
                      second: TextFormField(
                        controller: _ptcCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText:
                              hosp ? 'Default PTC (₹) *' : 'Default PTC (₹)',
                        ),
                        validator: (v) {
                          final raw = v?.trim() ?? '';
                          if (hosp && raw.isEmpty) {
                            return 'Required in hospital mode';
                          }
                          if (raw.isNotEmpty &&
                              (double.tryParse(raw) ?? -1) < 0) {
                            return 'Must be >= 0';
                          }
                          return null;
                        },
                      ),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TickActionButton(
          label: 'Save Medicine',
          loadingLabel: 'Saving…',
          successLabel: 'Saved',
          icon: Icons.check_rounded,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _ProductBatchesCurtainBody extends StatefulWidget {
  final Product product;
  final AppUser actor;
  final InventoryService inventoryService;

  const _ProductBatchesCurtainBody({
    required this.product,
    required this.actor,
    required this.inventoryService,
  });

  @override
  State<_ProductBatchesCurtainBody> createState() =>
      _ProductBatchesCurtainBodyState();
}

class _ProductBatchesCurtainBodyState
    extends State<_ProductBatchesCurtainBody> {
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
    final tokens = context.pharmacyColors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              StatusPill(
                label: 'Sellable: ${widget.product.totalSellableStock} units',
                tone: widget.product.totalSellableStock > 0
                    ? StatusTone.success
                    : StatusTone.danger,
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _addBatch,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Batch'),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: FutureBuilder<List<InventoryBatch>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: GreyShapesSkeleton(rows: 4),
                );
              }
              final batches = snap.data!;
              if (batches.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: GreyShapesBackdrop(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No batches recorded for ${widget.product.name} yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: tokens.inkSecondary),
                        ),
                      ),
                    ),
                  ),
                );
              }
              final now = DateTime.now();
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: batches.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final b = batches[i];
                  final expired = b.isExpiredAt(now);
                  return GrowingCard(
                    staggerIndex: i,
                    highlight: expired && b.quantity > 0,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Batch ${b.batchNumber}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Exp: ${Formatters.dateOnly(b.expiryDate)} • PTC ${Formatters.currency(b.ptc)} • ${b.supplierName.isEmpty ? "No supplier" : b.supplierName}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: tokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label:
                              '${b.quantity} units${expired ? " (Expired)" : ""}',
                          tone: expired
                              ? StatusTone.danger
                              : (b.quantity > 0
                                  ? StatusTone.success
                                  : StatusTone.neutral),
                        ),
                      ],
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
  final _shakeCtrl = SoftShakeController();
  final _batchNoCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _purchaseCtrl = TextEditingController();
  late final TextEditingController _ptrCtrl;
  late final TextEditingController _ptcCtrl;
  final _supplierCtrl = TextEditingController();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));
  String? _error;

  @override
  void initState() {
    super.initState();
    _ptrCtrl = TextEditingController(text: widget.product.defaultPtr.toString());
    _ptcCtrl = TextEditingController(text: widget.product.defaultPtc.toString());
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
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

  Future<bool> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      _shakeCtrl.shake();
      return false;
    }
    setState(() => _error = null);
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
      return true;
    } catch (e) {
      setState(() => _error = e.toString());
      _shakeCtrl.shake();
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: DrawnUnderline(
        child: Text('Add Batch — ${widget.product.name}'),
      ),
      content: SoftShake(
        controller: _shakeCtrl,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            width: double.maxFinite,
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
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error),
                        ),
                      ),
                    TextFormField(
                      controller: _batchNoCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Batch Number *'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Batch number required'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Unit Quantity *'),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        return n == null || n <= 0
                            ? 'Enter positive integer'
                            : null;
                      },
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Expiry Date'),
                      subtitle: Text(Formatters.dateOnly(_expiryDate)),
                      trailing: OutlinedButton.icon(
                        onPressed: _pickExpiry,
                        icon: const Icon(Icons.calendar_today_outlined,
                            size: 16),
                        label: const Text('Pick Date'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ResponsiveFieldRow(
                      breakpoint: 400,
                      first: TextFormField(
                        controller: _ptrCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'PTR (₹)'),
                      ),
                      second: TextFormField(
                        controller: _ptcCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'PTC (₹)'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ResponsiveFieldRow(
                      breakpoint: 400,
                      first: TextFormField(
                        controller: _purchaseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Purchase Price (₹)'),
                      ),
                      second: TextFormField(
                        controller: _supplierCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Supplier Name'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TickActionButton(
          label: 'Save Batch',
          loadingLabel: 'Adding…',
          successLabel: 'Batch Added',
          icon: Icons.add_box_outlined,
          onPressed: _save,
        ),
      ],
    );
  }
}
