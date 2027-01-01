import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:printing/printing.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/sale_record.dart';
import '../models/store_config.dart';
import '../services/inventory_service.dart';
import '../services/receipt_pdf_service.dart';
import '../services/sales_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class _PosCartItem {
  final Product product;
  final List<InventoryBatch> sellableBatches;
  int quantity = 1;
  String? overrideBatchId;

  _PosCartItem({
    required this.product,
    required this.sellableBatches,
  });

  InventoryBatch? get activeSelectedBatch {
    if (sellableBatches.isEmpty) return null;
    if (overrideBatchId != null) {
      final found = sellableBatches.where((b) => b.id == overrideBatchId);
      if (found.isNotEmpty) return found.first;
    }
    return sellableBatches.first; // FEFO earliest-expiring
  }

  double get unitPrice {
    final batch = activeSelectedBatch;
    if (batch != null && batch.ptc > 0) return batch.ptc;
    return product.defaultPtc;
  }
}

class _HeldBill {
  final String label;
  final List<_PosCartItem> items;
  final String phone;
  final String doctor;
  final String paymentMode;

  const _HeldBill({
    required this.label,
    required this.items,
    required this.phone,
    required this.doctor,
    required this.paymentMode,
  });
}

class BarcodeSaleScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;

  const BarcodeSaleScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.dataStore,
  });

  @override
  State<BarcodeSaleScreen> createState() => _BarcodeSaleScreenState();
}

class _BarcodeSaleScreenState extends State<BarcodeSaleScreen> {
  final _inventoryService = InventoryService();
  final _salesService = SalesService();
  final _barcodeCtrl = TextEditingController();
  final _barcodeFocus = FocusNode();
  final _phoneCtrl = TextEditingController();
  final _doctorCtrl = TextEditingController();
  final _scannerShakeCtrl = SoftShakeController();
  final _billShakeCtrl = SoftShakeController();

  final List<_PosCartItem> _cart = [];
  final List<_HeldBill> _heldBills = [];
  String _searchQuery = '';
  String _selectedCategory = '';
  String _paymentMode = 'Cash';

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _barcodeFocus.dispose();
    _phoneCtrl.dispose();
    _doctorCtrl.dispose();
    _scannerShakeCtrl.dispose();
    _billShakeCtrl.dispose();
    super.dispose();
  }

  Future<void> _addByBarcode(String rawCode, List<Product> products) async {
    final code = rawCode.trim();
    if (code.isEmpty) {
      _scannerShakeCtrl.shake();
      return;
    }

    final matches = products.where(
      (p) =>
          p.isActive &&
          p.barcodes.any((b) => b.toLowerCase() == code.toLowerCase()),
    );
    if (matches.isEmpty) {
      _scannerShakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No active product found for barcode "$code".')),
        );
      }
      return;
    }

    await _addProductToCart(matches.first);
    _barcodeCtrl.clear();
    _barcodeFocus.requestFocus();
  }

  Future<void> _addProductToCart(Product product) async {
    final existingIdx = _cart.indexWhere((c) => c.product.id == product.id);
    if (existingIdx != -1) {
      setState(() => _cart[existingIdx].quantity++);
      return;
    }

    final batches = await _inventoryService.fetchProductBatches(product.id);
    final now = DateTime.now();
    final sellable = batches.where((b) => b.isSellableAt(now)).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));

    if (sellable.isEmpty) {
      _scannerShakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${product.name} has 0 non-expired sellable units.'),
          ),
        );
      }
      return;
    }

    setState(() {
      _cart.add(_PosCartItem(product: product, sellableBatches: sellable));
    });
  }

  Future<void> _openCameraScanner(List<Product> products) async {
    final scanned = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const DrawnUnderline(child: Text('Scan Product Barcode')),
        content: SizedBox(
          width: 380,
          height: 290,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: MobileScanner(
              onDetect: (capture) {
                final code = capture.barcodes.isNotEmpty
                    ? capture.barcodes.first.rawValue
                    : null;
                if (code != null && code.trim().isNotEmpty) {
                  Navigator.pop(ctx, code.trim());
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (scanned != null) {
      await _addByBarcode(scanned, products);
    }
  }

  void _holdCurrentBill() {
    if (_cart.isEmpty) {
      _billShakeCtrl.shake();
      return;
    }
    setState(() {
      _heldBills.add(_HeldBill(
        label: 'Held #${_heldBills.length + 1} (${_cart.length} items)',
        items: List.of(_cart),
        phone: _phoneCtrl.text,
        doctor: _doctorCtrl.text,
        paymentMode: _paymentMode,
      ));
      _cart.clear();
      _phoneCtrl.clear();
      _doctorCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bill parked in Held Bills.')),
    );
  }

  void _recallHeldBill(int index) {
    final held = _heldBills[index];
    setState(() {
      if (_cart.isNotEmpty) {
        _heldBills.add(_HeldBill(
          label: 'Held #${_heldBills.length + 1} (${_cart.length} items)',
          items: List.of(_cart),
          phone: _phoneCtrl.text,
          doctor: _doctorCtrl.text,
          paymentMode: _paymentMode,
        ));
      }
      _heldBills.removeAt(index);
      _cart
        ..clear()
        ..addAll(held.items);
      _phoneCtrl.text = held.phone;
      _doctorCtrl.text = held.doctor;
      _paymentMode = held.paymentMode;
    });
  }

  Future<bool> _checkout() async {
    if (_cart.isEmpty) {
      _billShakeCtrl.shake();
      return false;
    }

    final hasRx = _cart.any((c) => c.product.requiresPrescription);
    if (hasRx) {
      final confirmedRx = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const DrawnUnderline(
            child: Text('Prescription Verification (Rx)'),
          ),
          content: const Text(
            'This bill contains Prescription Required (Rx) medicine(s). Confirm that a valid medical prescription has been verified at the counter.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Prescription Verified'),
            ),
          ],
        ),
      );
      if (confirmedRx != true) return false;
    }

    try {
      final requests = _cart
          .map((c) => CartLineRequest(
                product: c.product,
                quantity: c.quantity,
                overrideBatchId: c.overrideBatchId,
              ))
          .toList();

      final sale = await _salesService.completeBarcodeSale(
        cartLines: requests,
        actor: widget.user,
      );

      final phone = _phoneCtrl.text;
      final doctor = _doctorCtrl.text;
      final payMode = _paymentMode;

      if (!mounted) return false;
      setState(() {
        _cart.clear();
        _phoneCtrl.clear();
        _doctorCtrl.clear();
      });

      _openReceiptCurtain(
        sale,
        paymentMode: payMode,
        phone: phone,
        doctor: doctor,
        hasRxItems: hasRx,
      );
      return true;
    } catch (e) {
      _billShakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sale failed: $e')),
        );
      }
      return false;
    } finally {
      _barcodeFocus.requestFocus();
    }
  }

  void _openReceiptCurtain(
    SaleRecord sale, {
    required String paymentMode,
    required String phone,
    required String doctor,
    required bool hasRxItems,
  }) {
    showCurtainSheet(
      context: context,
      title: 'Receipt • ${sale.saleNumber}',
      subtitle: '${Formatters.dateTime(sale.createdAt)} • $paymentMode',
      width: 460,
      builder: (ctx) {
        final tokens = ctx.pharmacyColors;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GreyShapesBackdrop(
                borderRadius: 14,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StatusPill(
                        label: 'Atomic Sale Committed',
                        tone: StatusTone.success,
                        icon: Icons.check_circle_outline,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Cashier: ${sale.soldByName.isNotEmpty ? sale.soldByName : sale.soldByRole}',
                        style: TextStyle(
                            fontSize: 13, color: tokens.inkSecondary),
                      ),
                      if (phone.trim().isNotEmpty)
                        Text('Customer Phone: ${phone.trim()}',
                            style: TextStyle(
                                fontSize: 13, color: tokens.inkSecondary)),
                      if (doctor.trim().isNotEmpty)
                        Text('Prescriber: ${doctor.trim()}',
                            style: TextStyle(
                                fontSize: 13, color: tokens.inkSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: sale.items.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final item = sale.items[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.productName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                Text(
                                  'Batch ${item.batchNumber} • ${item.qty} × ${Formatters.currency(item.unitPtc)}',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: tokens.inkSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            Formatters.currency(item.lineTotal),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Grand Total',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(
                      Formatters.currency(sale.totalAmount),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              TickActionButton(
                label: 'Print / Save PDF Receipt',
                loadingLabel: 'Preparing PDF…',
                successLabel: 'Ready',
                icon: Icons.print_outlined,
                onPressed: () async {
                  await Printing.layoutPdf(
                    name: '${sale.saleNumber}.pdf',
                    onLayout: (_) => ReceiptPdfService.buildSaleReceiptPdf(
                      sale: sale,
                      config: widget.storeConfig,
                      paymentMode: paymentMode,
                      customerPhone: phone,
                      doctorName: doctor,
                      hasRxItems: hasRxItems,
                    ),
                  );
                  return true;
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        final products = store.products;
        final categories = products
            .where((p) => p.isActive && p.category.trim().isNotEmpty)
            .map((p) => p.category.trim())
            .toSet()
            .toList()
          ..sort();

        final quickMatches = products.where((p) {
          if (!p.isActive) return false;
          if (_selectedCategory.isNotEmpty &&
              p.category.trim() != _selectedCategory) {
            return false;
          }
          if (_searchQuery.trim().isEmpty) {
            return p.totalSellableStock > 0;
          }
          return p.matchesQuery(_searchQuery);
        }).take(24).toList();

        final total = _cart.fold<double>(
          0,
          (sum, item) => sum + (item.unitPrice * item.quantity),
        );
        final totalUnits = _cart.fold<int>(0, (sum, item) => sum + item.quantity);

        return ShrinkingHeadlineScaffold(
          title: 'Barcode Sale',
          subtitle: 'FEFO earliest-expiring auto-deduction with manual batch override',
          actions: [
            if (_heldBills.isNotEmpty)
              PopupMenuButton<int>(
                tooltip: 'Recall Held Bill',
                onSelected: _recallHeldBill,
                itemBuilder: (_) => [
                  for (var i = 0; i < _heldBills.length; i++)
                    PopupMenuItem(
                      value: i,
                      child: Text(_heldBills[i].label),
                    ),
                ],
                child: Chip(
                  avatar: Icon(Icons.pause_circle_outline,
                      size: 18, color: scheme.primary),
                  label: Text('${_heldBills.length} Held Bill(s)'),
                ),
              ),
          ],
          body: !store.productsReady
              ? const GreyShapesSkeleton(rows: 5)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 900;

                    final leftPane = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SoftShake(
                          controller: _scannerShakeCtrl,
                          child: GrowingCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _barcodeCtrl,
                                        focusNode: _barcodeFocus,
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Scan barcode (USB/Bluetooth scanner + Enter)',
                                          prefixIcon:
                                              Icon(Icons.qr_code_scanner_rounded),
                                        ),
                                        onSubmitted: (v) =>
                                            _addByBarcode(v, products),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    FilledButton.tonalIcon(
                                      onPressed: () =>
                                          _openCameraScanner(products),
                                      icon: const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 18),
                                      label: const Text('Scan'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Search medicine by name, generic, brand or composition',
                                    prefixIcon: Icon(Icons.search_rounded),
                                  ),
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                ),
                                if (categories.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: GlidingTabBar<String>(
                                      selectedValue:
                                          categories.contains(_selectedCategory)
                                              ? _selectedCategory
                                              : '',
                                      onChanged: (v) => setState(
                                          () => _selectedCategory = v),
                                      items: [
                                        const GlidingTabItem(
                                            value: '', label: 'All'),
                                        for (final c in categories.take(5))
                                          GlidingTabItem(value: c, label: c),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        GrowingCard(
                          padding: EdgeInsets.zero,
                          child: quickMatches.isEmpty
                              ? GreyShapesBackdrop(
                                  child: Padding(
                                    padding: const EdgeInsets.all(28),
                                    child: Center(
                                      child: Text(
                                        'No matching active medicines.',
                                        style: TextStyle(
                                            color: tokens.inkSecondary),
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: quickMatches.length,
                                  separatorBuilder: (_, _) => const Divider(),
                                  itemBuilder: (context, idx) {
                                    final p = quickMatches[idx];
                                    return ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 4),
                                      title: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              p.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          if (p.requiresPrescription) ...[
                                            const SizedBox(width: 6),
                                            const StatusPill(
                                              label: 'Rx',
                                              tone: StatusTone.info,
                                            ),
                                          ],
                                        ],
                                      ),
                                      subtitle: Text(
                                        '${p.genericName.isNotEmpty ? "${p.genericName} • " : ""}Stock: ${p.totalSellableStock} • PTC ${Formatters.currency(p.defaultPtc)}',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            color: tokens.inkSecondary),
                                      ),
                                      trailing: FilledButton.tonal(
                                        onPressed: p.totalSellableStock > 0
                                            ? () => _addProductToCart(p)
                                            : null,
                                        child: const Text('Add'),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );

                    final rightPane = SoftShake(
                      controller: _billShakeCtrl,
                      child: GrowingCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: DrawnUnderline(
                                    child: Text(
                                      'Current Bill',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                ),
                                StatusPill(
                                  label:
                                      '${_cart.length} items, $totalUnits units',
                                  tone: _cart.isEmpty
                                      ? StatusTone.neutral
                                      : StatusTone.info,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_cart.isEmpty)
                              GreyShapesBackdrop(
                                borderRadius: 12,
                                child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Column(
                                    children: [
                                      Icon(Icons.receipt_long_outlined,
                                          size: 36, color: tokens.inkMuted),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Scan a barcode or tap Add on any medicine to start billing.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            color: tokens.inkSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (var i = 0; i < _cart.length; i++) ...[
                                    if (i > 0)
                                      const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 10),
                                        child: Divider(),
                                      ),
                                    _CartLineWidget(
                                      item: _cart[i],
                                      onRemove: () =>
                                          setState(() => _cart.removeAt(i)),
                                      onBatchChanged: (v) => setState(
                                          () => _cart[i].overrideBatchId = v),
                                      onDecrement: _cart[i].quantity > 1
                                          ? () => setState(
                                              () => _cart[i].quantity--)
                                          : null,
                                      onIncrement: () => setState(
                                          () => _cart[i].quantity++),
                                    ),
                                  ],
                                ],
                              ),
                            const SizedBox(height: 16),
                            const Divider(),
                            const SizedBox(height: 14),
                            ResponsiveFieldRow(
                              breakpoint: 440,
                              first: TextField(
                                controller: _phoneCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Customer phone (optional)',
                                ),
                              ),
                              second: TextField(
                                controller: _doctorCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Doctor (for Rx items)',
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            GlidingTabBar<String>(
                              expand: true,
                              selectedValue: _paymentMode,
                              onChanged: (v) =>
                                  setState(() => _paymentMode = v),
                              items: const [
                                GlidingTabItem(
                                    value: 'Cash',
                                    label: 'Cash',
                                    icon: Icons.payments_outlined),
                                GlidingTabItem(
                                    value: 'UPI',
                                    label: 'UPI',
                                    icon: Icons.qr_code_rounded),
                                GlidingTabItem(
                                    value: 'Card',
                                    label: 'Card',
                                    icon: Icons.credit_card_outlined),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  Formatters.currency(total),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TickActionButton(
                              label: 'Complete Sale & Print',
                              loadingLabel: 'Recording Atomic Sale…',
                              successLabel: 'Sale Completed',
                              icon: Icons.check_circle_outline_rounded,
                              onPressed: _cart.isEmpty ? null : _checkout,
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed:
                                  _cart.isEmpty ? null : _holdCurrentBill,
                              icon: const Icon(Icons.pause_circle_outline,
                                  size: 18),
                              label: const Text('Hold Bill'),
                            ),
                          ],
                        ),
                      ),
                    );

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: leftPane),
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: rightPane),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        rightPane,
                        const SizedBox(height: 16),
                        leftPane,
                      ],
                    );
                  },
                ),
        );
      },
    );
  }
}

class _CartLineWidget extends StatelessWidget {
  final _PosCartItem item;
  final VoidCallback onRemove;
  final ValueChanged<String?> onBatchChanged;
  final VoidCallback? onDecrement;
  final VoidCallback onIncrement;

  const _CartLineWidget({
    required this.item,
    required this.onRemove,
    required this.onBatchChanged,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.product.name,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            Text(
              Formatters.currency(item.unitPrice * item.quantity),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            IconButton(
              tooltip: 'Remove',
              onPressed: onRemove,
              icon: Icon(Icons.delete_outline, color: tokens.danger, size: 19),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final batchDropdown = DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: item.overrideBatchId,
              decoration:
                  const InputDecoration(labelText: 'Batch (FEFO default)'),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    'Auto FEFO: ${item.sellableBatches.first.batchNumber} (${Formatters.dateOnly(item.sellableBatches.first.expiryDate)}, ${item.sellableBatches.first.quantity} left)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final b in item.sellableBatches)
                  DropdownMenuItem<String?>(
                    value: b.id,
                    child: Text(
                      'Override: ${b.batchNumber} (${Formatters.dateOnly(b.expiryDate)}, ${b.quantity} left)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: onBatchChanged,
            );

            final qtyStepper = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onDecrement,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onIncrement,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            );

            if (constraints.maxWidth < 380) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  batchDropdown,
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: qtyStepper,
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: batchDropdown),
                const SizedBox(width: 6),
                qtyStepper,
              ],
            );
          },
        ),
      ],
    );
  }
}
