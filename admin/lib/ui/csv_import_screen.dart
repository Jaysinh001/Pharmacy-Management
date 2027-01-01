import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/csv_import_models.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import '../services/import_service.dart';
import '../services/inventory_service.dart';

class CsvImportScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;

  const CsvImportScreen({
    super.key,
    required this.user,
    required this.storeConfig,
  });

  @override
  State<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends State<CsvImportScreen> {
  final _inventoryService = InventoryService();
  final _importService = ImportService();

  ImportMode _mode = ImportMode.stockReceipt;
  String? _fileName;
  ParsedSpreadsheet? _sheet;
  ImportColumnMapping _mapping = const ImportColumnMapping();
  List<ValidatedImportRow> _preview = const [];
  bool _committing = false;

  Future<void> _pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx', 'xls'],
    );
    if (file == null) return;
    final bytes = await file.xFile.readAsBytes();

    final parsed = ImportService.parseFileBytes(
      bytes: bytes,
      fileName: file.name,
    );
    setState(() {
      _fileName = file.name;
      _sheet = parsed;
      _mapping = ImportService.autoDetectMapping(parsed.headers);
      _preview = const [];
    });
  }

  void _runDryRun(List<Product> products) {
    if (_sheet == null) return;
    final validated = ImportService.validateDryRun(
      sheet: _sheet!,
      mapping: _mapping,
      mode: _mode,
      storeConfig: widget.storeConfig,
      existingProducts: products,
    );
    setState(() => _preview = validated);
  }

  Future<void> _commitValid(List<Product> products) async {
    setState(() => _committing = true);
    try {
      final count = await _importService.commitValidRows(
        rows: _preview,
        mode: _mode,
        existingProducts: products,
        actor: widget.user,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Successfully committed $count imported row(s).')),
      );
      setState(() {
        _preview = const [];
        _sheet = null;
        _fileName = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _committing = false);
    }
  }

  Widget _colDropdown(
    String label,
    int? current,
    List<String> headers,
    void Function(int?) onChanged,
  ) {
    return SizedBox(
      width: 210,
      child: DropdownButtonFormField<int?>(
        initialValue: current,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem<int?>(value: null, child: Text('— Not mapped —')),
          for (var i = 0; i < headers.length; i++)
            DropdownMenuItem<int?>(
              value: i,
              child: Text(headers[i], overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Product>>(
      stream: _inventoryService.streamProducts(),
      builder: (context, prodSnap) {
        final products = prodSnap.data ?? const <Product>[];
        final validCount = _preview.where((r) => r.isValid).length;
        final errorCount =
            _preview.where((r) => r.severity == ValidationSeverity.error).length;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'POS / Stock CSV & Excel Importer',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Upload .csv or .xlsx from your billing/POS system, map columns, and verify the dry-run preview before writing to live inventory.',
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SegmentedButton<ImportMode>(
                          segments: const [
                            ButtonSegment(
                              value: ImportMode.stockReceipt,
                              label: Text('Initial Stock / Batch Receipt'),
                            ),
                            ButtonSegment(
                              value: ImportMode.posSales,
                              label: Text('POS Sales Deduction'),
                            ),
                          ],
                          selected: {_mode},
                          onSelectionChanged: (v) => setState(() {
                            _mode = v.first;
                            _preview = const [];
                          }),
                        ),
                        FilledButton.icon(
                          onPressed: _pickFile,
                          icon: const Icon(Icons.file_open_outlined),
                          label: Text(_fileName == null
                              ? 'Choose CSV / XLSX'
                              : 'File: $_fileName'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_sheet != null) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Column Mapping (${_sheet!.rows.length} rows detected)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _colDropdown('Barcode / SKU', _mapping.barcodeCol,
                              _sheet!.headers, (v) {
                            setState(() => _mapping =
                                _mapping.copyWith(barcodeCol: () => v));
                          }),
                          _colDropdown('Medicine Name', _mapping.nameCol,
                              _sheet!.headers, (v) {
                            setState(() =>
                                _mapping = _mapping.copyWith(nameCol: () => v));
                          }),
                          _colDropdown(
                              'Quantity *', _mapping.qtyCol, _sheet!.headers,
                              (v) {
                            setState(() =>
                                _mapping = _mapping.copyWith(qtyCol: () => v));
                          }),
                          if (_mode == ImportMode.stockReceipt) ...[
                            _colDropdown('Batch No *', _mapping.batchNumberCol,
                                _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(batchNumberCol: () => v));
                            }),
                            _colDropdown('Expiry Date *',
                                _mapping.expiryDateCol, _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(expiryDateCol: () => v));
                            }),
                            _colDropdown('Generic Name', _mapping.genericCol,
                                _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(genericCol: () => v));
                            }),
                            _colDropdown('Brand Name', _mapping.brandCol,
                                _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(brandCol: () => v));
                            }),
                            _colDropdown('Manufacturer', _mapping.manufacturerCol,
                                _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(manufacturerCol: () => v));
                            }),
                            _colDropdown('Rx Required', _mapping.rxCol,
                                _sheet!.headers, (v) {
                              setState(() =>
                                  _mapping = _mapping.copyWith(rxCol: () => v));
                            }),
                            _colDropdown('PTR (₹)', _mapping.ptrCol,
                                _sheet!.headers, (v) {
                              setState(() =>
                                  _mapping = _mapping.copyWith(ptrCol: () => v));
                            }),
                          ],
                          _colDropdown(
                              'PTC / Rate (₹)', _mapping.ptcCol, _sheet!.headers,
                              (v) {
                            setState(() =>
                                _mapping = _mapping.copyWith(ptcCol: () => v));
                          }),
                          if (_mode == ImportMode.posSales)
                            _colDropdown('Sale / Bill No',
                                _mapping.saleNumberCol, _sheet!.headers, (v) {
                              setState(() => _mapping =
                                  _mapping.copyWith(saleNumberCol: () => v));
                            }),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _runDryRun(products),
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Run Dry-Run Validation Preview'),
                          ),
                          if (_preview.isNotEmpty)
                            FilledButton.icon(
                              onPressed: validCount == 0 || _committing
                                  ? null
                                  : () => _commitValid(products),
                              icon: const Icon(Icons.cloud_upload_outlined),
                              label: Text(
                                _committing
                                    ? 'Committing…'
                                    : 'Commit $validCount Valid Row(s)',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_preview.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dry-Run Validation Preview — $validCount Valid, $errorCount Error(s)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      for (final row in _preview.take(100))
                        ListTile(
                          dense: true,
                          leading: Icon(
                            row.severity == ValidationSeverity.error
                                ? Icons.error
                                : (row.severity == ValidationSeverity.warning
                                    ? Icons.warning_amber
                                    : Icons.check_circle),
                            color: row.severity == ValidationSeverity.error
                                ? Theme.of(context).colorScheme.error
                                : (row.severity == ValidationSeverity.warning
                                    ? Colors.orange
                                    : Colors.green),
                          ),
                          title: Text(
                            'Row ${row.rowNumber}: ${row.name.isNotEmpty ? row.name : row.barcode} • Qty ${row.quantity}${row.batchNumber.isNotEmpty ? " • Batch ${row.batchNumber}" : ""}${row.expiryDate != null ? " • Exp ${Formatters.dateOnly(row.expiryDate)}" : ""}',
                          ),
                          subtitle: row.messages.isEmpty
                              ? const Text('Ready to import')
                              : Text(row.messages.join(' | ')),
                        ),
                    ],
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
