import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/inventory_batch.dart';
import '../models/product.dart';
import '../models/sale_record.dart';
import '../models/store_config.dart';
import '../services/inventory_service.dart';
import '../services/sales_service.dart';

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

class BarcodeSaleScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;

  const BarcodeSaleScreen({
    super.key,
    required this.user,
    required this.storeConfig,
  });

  @override
  State<BarcodeSaleScreen> createState() => _BarcodeSaleScreenState();
}

class _BarcodeSaleScreenState extends State<BarcodeSaleScreen> {
  final _inventoryService = InventoryService();
  final _salesService = SalesService();
  final _barcodeCtrl = TextEditingController();
  final _barcodeFocus = FocusNode();

  final List<_PosCartItem> _cart = [];
  bool _checkingOut = false;
  String _searchQuery = '';

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _barcodeFocus.dispose();
    super.dispose();
  }

  Future<void> _addByBarcode(String rawCode, List<Product> products) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final matches = products.where(
      (p) => p.isActive && p.barcodes.any((b) => b.toLowerCase() == code.toLowerCase()),
    );
    if (matches.isEmpty) {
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
        title: const Text('Scan Product Barcode'),
        content: SizedBox(
          width: 360,
          height: 280,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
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

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;

    final hasRx = _cart.any((c) => c.product.requiresPrescription);
    if (hasRx) {
      final confirmedRx = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Prescription Verification (Rx)'),
          content: const Text(
            'This sale contains Prescription Required (Rx) medicine(s). Confirm that a valid medical prescription has been verified at the counter.',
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
      if (confirmedRx != true) return;
    }

    setState(() => _checkingOut = true);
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

      if (!mounted) return;
      setState(() => _cart.clear());
      await _showReceiptDialog(sale);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sale failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingOut = false);
      _barcodeFocus.requestFocus();
    }
  }

  Future<void> _showReceiptDialog(SaleRecord sale) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sale Completed — ${sale.saleNumber}'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Date: ${Formatters.dateTime(sale.createdAt)}'),
              Text('Cashier: ${sale.soldByName} (${sale.soldByRole})'),
              const Divider(),
              for (final item in sale.items)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.productName),
                  subtitle: Text(
                      'Batch ${item.batchNumber} • ${item.qty} × ${Formatters.currency(item.unitPtc)}'),
                  trailing: Text(Formatters.currency(item.lineTotal)),
                ),
              const Divider(),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Total: ${Formatters.currency(sale.totalAmount)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Product>>(
      stream: _inventoryService.streamProducts(),
      builder: (context, snap) {
        final products = snap.data ?? const <Product>[];
        final quickMatches = _searchQuery.trim().isEmpty
            ? products.where((p) => p.isActive && p.totalSellableStock > 0).take(12).toList()
            : products
                .where((p) => p.isActive && p.matchesQuery(_searchQuery))
                .take(20)
                .toList();

        final total = _cart.fold<double>(
          0,
          (sum, item) => sum + (item.unitPrice * item.quantity),
        );

        return Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final leftPane = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _barcodeCtrl,
                          focusNode: _barcodeFocus,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Scan Barcode (USB/Bluetooth scanner + Enter)',
                            prefixIcon: Icon(Icons.qr_code_scanner),
                          ),
                          onSubmitted: (v) => _addByBarcode(v, products),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => _openCameraScanner(products),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Or search product manually…',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: Card(
                      child: quickMatches.isEmpty
                          ? const Center(child: Text('No matching active products.'))
                          : ListView.separated(
                              itemCount: quickMatches.length,
                              separatorBuilder: (_, _) => const Divider(height: 1),
                              itemBuilder: (context, idx) {
                                final p = quickMatches[idx];
                                return ListTile(
                                  title: Text(p.name),
                                  subtitle: Text(
                                    'Stock: ${p.totalSellableStock} • PTC ${Formatters.currency(p.defaultPtc)}${p.requiresPrescription ? " • Rx" : ""}',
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
                  ),
                ],
              );

              final rightPane = Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Current Bill (FEFO Default Deduction)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _cart.isEmpty
                            ? const Center(
                                child: Text('Scan a barcode or add medicines to begin.'),
                              )
                            : ListView.separated(
                                itemCount: _cart.length,
                                separatorBuilder: (_, _) => const Divider(),
                                itemBuilder: (context, i) {
                                  final item = _cart[i];
                                  final selectedBatch = item.activeSelectedBatch;
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.product.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                setState(() => _cart.removeAt(i)),
                                            icon: const Icon(Icons.delete_outline),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: DropdownButtonFormField<String?>(
                                              initialValue: item.overrideBatchId,
                                              decoration: const InputDecoration(
                                                labelText: 'Batch (FEFO default)',
                                              ),
                                              items: [
                                                DropdownMenuItem<String?>(
                                                  value: null,
                                                  child: Text(
                                                    'Auto FEFO: ${item.sellableBatches.first.batchNumber} (Exp ${Formatters.dateOnly(item.sellableBatches.first.expiryDate)}, ${item.sellableBatches.first.quantity} left)',
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                for (final b in item.sellableBatches)
                                                  DropdownMenuItem<String?>(
                                                    value: b.id,
                                                    child: Text(
                                                      'Override: ${b.batchNumber} (Exp ${Formatters.dateOnly(b.expiryDate)}, ${b.quantity} left)',
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                              ],
                                              onChanged: (v) => setState(
                                                  () => item.overrideBatchId = v),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          IconButton(
                                            onPressed: item.quantity > 1
                                                ? () => setState(() => item.quantity--)
                                                : null,
                                            icon: const Icon(Icons.remove_circle_outline),
                                          ),
                                          Text(
                                            '${item.quantity}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                setState(() => item.quantity++),
                                            icon: const Icon(Icons.add_circle_outline),
                                          ),
                                        ],
                                      ),
                                      if (selectedBatch != null)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'Rate: ${Formatters.currency(item.unitPrice)} × ${item.quantity} = ${Formatters.currency(item.unitPrice * item.quantity)}',
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            Formatters.currency(total),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed:
                            _cart.isEmpty || _checkingOut ? null : _checkout,
                        icon: const Icon(Icons.check_circle_outline),
                        label: Text(
                          _checkingOut ? 'Processing…' : 'Complete Atomic Sale',
                        ),
                      ),
                    ],
                  ),
                ),
              );

              if (wide) {
                return Row(
                  children: [
                    Expanded(flex: 5, child: leftPane),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: rightPane),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(child: leftPane),
                  const SizedBox(height: 12),
                  Expanded(child: rightPane),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
