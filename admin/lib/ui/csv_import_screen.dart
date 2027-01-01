import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/file_downloader.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/csv_import_models.dart';
import '../models/product.dart';
import '../models/store_config.dart';
import '../services/import_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class CsvImportScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;

  const CsvImportScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.dataStore,
  });

  @override
  State<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends State<CsvImportScreen> {
  final _importService = ImportService();
  final _shakeCtrl = SoftShakeController();

  ImportMode _mode = ImportMode.stockReceipt;
  int _step = 0; // 0: Upload, 1: Match columns, 2: Check errors
  String? _fileName;
  ParsedSpreadsheet? _sheet;
  ImportColumnMapping _mapping = const ImportColumnMapping();
  List<ValidatedImportRow> _preview = const [];
  String _previewFilter = 'all'; // 'all' | 'valid' | 'errors'

  @override
  void dispose() {
    _shakeCtrl.dispose();
    super.dispose();
  }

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
    if (parsed.headers.isEmpty) {
      _shakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Selected spreadsheet appears empty or unreadable.')),
        );
      }
      return;
    }
    setState(() {
      _fileName = file.name;
      _sheet = parsed;
      _mapping = ImportService.autoDetectMapping(parsed.headers);
      _preview = const [];
      _step = 1;
    });
  }

  Future<bool> _downloadTemplate() async {
    final content = _mode == ImportMode.stockReceipt
        ? 'Barcode,Medicine Name,Generic,Brand,Manufacturer,Category,Pack,Rx,Batch,Expiry,Qty,PTR,PTC,Supplier\n'
            '8901234500011,Dolo 650,Paracetamol 650mg,Dolo,Micro Labs,Pain & Fever,15 Tablets,false,B204,2027-11-30,100,24.00,32.00,Acme Pharma\n'
        : 'Barcode,Medicine Name,Qty,PTC,Sale Number\n'
            '8901234500011,Dolo 650,2,32.00,POS-1001\n';
    await downloadTextFile(
      filename: _mode == ImportMode.stockReceipt
          ? 'pharmacy-stock-template.csv'
          : 'pharmacy-pos-sales-template.csv',
      content: content,
      mimeType: 'text/csv;charset=utf-8',
    );
    return true;
  }

  void _runDryRun(List<Product> products) {
    if (_sheet == null) {
      _shakeCtrl.shake();
      return;
    }
    final validated = ImportService.validateDryRun(
      sheet: _sheet!,
      mapping: _mapping,
      mode: _mode,
      storeConfig: widget.storeConfig,
      existingProducts: products,
    );
    setState(() {
      _preview = validated;
      _step = 2;
    });
  }

  Future<bool> _commitValid(List<Product> products) async {
    final validCount = _preview.where((r) => r.isValid).length;
    if (validCount == 0) {
      _shakeCtrl.shake();
      return false;
    }
    try {
      final count = await _importService.commitValidRows(
        rows: _preview,
        mode: _mode,
        existingProducts: products,
        actor: widget.user,
      );
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Successfully committed $count imported row(s).')),
      );
      setState(() {
        _preview = const [];
        _sheet = null;
        _fileName = null;
        _step = 0;
      });
      return true;
    } catch (e) {
      _shakeCtrl.shake();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
      return false;
    }
  }

  Widget _colDropdown(
    String label,
    int? current,
    List<String> headers,
    void Function(int?) onChanged,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<int?>(
        isExpanded: true,
        initialValue: current,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: current != null
              ? Icon(Icons.check_circle,
                  size: 17, color: context.pharmacyColors.success)
              : null,
        ),
        items: [
          const DropdownMenuItem<int?>(
              value: null, child: Text('— Not mapped —')),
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
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final products = widget.dataStore.products;
        final validCount = _preview.where((r) => r.isValid).length;
        final errorCount =
            _preview.where((r) => r.severity == ValidationSeverity.error).length;

        final filteredPreview = _preview.where((r) {
          if (_previewFilter == 'valid') return r.isValid;
          if (_previewFilter == 'errors') {
            return r.severity == ValidationSeverity.error;
          }
          return true;
        }).toList();

        return ShrinkingHeadlineScaffold(
          title: 'CSV / Excel Import',
          subtitle:
              'Upload POS exports or stock sheets, map columns, and verify errors before committing',
          actions: [
            TickActionButton(
              outlined: true,
              icon: Icons.download_outlined,
              label: 'Download Template',
              successLabel: 'Downloaded',
              onPressed: _downloadTemplate,
            ),
          ],
          body: SoftShake(
            controller: _shakeCtrl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 4-Step Indicator Strip
                GlidingTabBar<int>(
                  expand: true,
                  selectedValue: _step,
                  onChanged: (target) {
                    if (target == 0) {
                      setState(() => _step = 0);
                    } else if (target == 1 && _sheet != null) {
                      setState(() => _step = 1);
                    } else if (target == 2 && _preview.isNotEmpty) {
                      setState(() => _step = 2);
                    } else {
                      _shakeCtrl.shake();
                    }
                  },
                  items: const [
                    GlidingTabItem(
                      value: 0,
                      label: '1. Upload',
                      icon: Icons.cloud_upload_outlined,
                    ),
                    GlidingTabItem(
                      value: 1,
                      label: '2. Match Columns',
                      icon: Icons.view_column_outlined,
                    ),
                    GlidingTabItem(
                      value: 2,
                      label: '3. Dry-Run & Import',
                      icon: Icons.fact_check_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                PageSlideSwitcher(
                  activeIndex: _step,
                  child: switch (_step) {
                    0 => GrowingCard(
                        key: const ValueKey('step-upload'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DrawnUnderline(
                              child: Text(
                                'Choose Import Type & File',
                                style:
                                    Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(height: 14),
                            GlidingTabBar<ImportMode>(
                              expand: true,
                              selectedValue: _mode,
                              onChanged: (v) => setState(() {
                                _mode = v;
                                _preview = const [];
                              }),
                              items: const [
                                GlidingTabItem(
                                  value: ImportMode.stockReceipt,
                                  label: 'Initial Stock / Batch Receipt',
                                  icon: Icons.inventory_2_outlined,
                                ),
                                GlidingTabItem(
                                  value: ImportMode.posSales,
                                  label: 'POS Sales Deduction',
                                  icon: Icons.point_of_sale_outlined,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            GreyShapesBackdrop(
                              borderRadius: 16,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: _pickFile,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 42, horizontal: 24),
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: scheme.primary
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Icon(
                                          Icons.upload_file_rounded,
                                          size: 32,
                                          color: scheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _fileName == null
                                            ? 'Select a .CSV or .XLSX spreadsheet'
                                            : 'Loaded: $_fileName (${_sheet?.rows.length ?? 0} rows)',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Columns are auto-matched and validated in a safe dry-run before touching live inventory.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: tokens.inkSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton.icon(
                                        onPressed: _pickFile,
                                        icon: const Icon(
                                            Icons.file_open_outlined,
                                            size: 18),
                                        label: const Text('Choose File'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    1 => GrowingCard(
                        key: const ValueKey('step-map'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(
                              title: 'Map Spreadsheet Columns',
                              subtitle:
                                  '$_fileName • ${_sheet?.rows.length ?? 0} rows detected',
                              trailing: TextButton.icon(
                                onPressed: _pickFile,
                                icon: const Icon(Icons.swap_horiz_rounded),
                                label: const Text('Change File'),
                              ),
                            ),
                            const SizedBox(height: 16),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final w = constraints.maxWidth;
                                final dropW = w < 500
                                    ? w
                                    : (w < 760 ? (w - 12) / 2 : 220.0);
                                return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    _colDropdown(
                                        'Barcode / SKU',
                                        _mapping.barcodeCol,
                                        _sheet!.headers, (v) {
                                      setState(() => _mapping = _mapping
                                          .copyWith(barcodeCol: () => v));
                                    }, dropW),
                                    _colDropdown(
                                        'Medicine Name',
                                        _mapping.nameCol,
                                        _sheet!.headers, (v) {
                                      setState(() => _mapping =
                                          _mapping.copyWith(nameCol: () => v));
                                    }, dropW),
                                    _colDropdown('Quantity *', _mapping.qtyCol,
                                        _sheet!.headers, (v) {
                                      setState(() => _mapping =
                                          _mapping.copyWith(qtyCol: () => v));
                                    }, dropW),
                                    if (_mode == ImportMode.stockReceipt) ...[
                                      _colDropdown(
                                          'Batch No *',
                                          _mapping.batchNumberCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(
                                                batchNumberCol: () => v));
                                      }, dropW),
                                      _colDropdown(
                                          'Expiry Date *',
                                          _mapping.expiryDateCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(
                                                expiryDateCol: () => v));
                                      }, dropW),
                                      _colDropdown(
                                          'Generic Name',
                                          _mapping.genericCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping = _mapping
                                            .copyWith(genericCol: () => v));
                                      }, dropW),
                                      _colDropdown(
                                          'Brand Name',
                                          _mapping.brandCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping = _mapping
                                            .copyWith(brandCol: () => v));
                                      }, dropW),
                                      _colDropdown(
                                          'Manufacturer',
                                          _mapping.manufacturerCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(
                                                manufacturerCol: () => v));
                                      }, dropW),
                                      _colDropdown('Rx Required',
                                          _mapping.rxCol, _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(rxCol: () => v));
                                      }, dropW),
                                      _colDropdown(
                                          'PTR (₹)',
                                          _mapping.ptrCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(ptrCol: () => v));
                                      }, dropW),
                                    ],
                                    _colDropdown(
                                        'PTC / Rate (₹)',
                                        _mapping.ptcCol,
                                        _sheet!.headers, (v) {
                                      setState(() => _mapping =
                                          _mapping.copyWith(ptcCol: () => v));
                                    }, dropW),
                                    if (_mode == ImportMode.posSales)
                                      _colDropdown(
                                          'Sale / Bill No',
                                          _mapping.saleNumberCol,
                                          _sheet!.headers, (v) {
                                        setState(() => _mapping =
                                            _mapping.copyWith(
                                                saleNumberCol: () => v));
                                      }, dropW),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton(
                                  onPressed: () => setState(() => _step = 0),
                                  child: const Text('Back'),
                                ),
                                FilledButton.icon(
                                  onPressed: () => _runDryRun(products),
                                  icon: const Icon(Icons.fact_check_outlined,
                                      size: 18),
                                  label: const Text(
                                      'Run Dry-Run Validation Preview'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    _ => GrowingCard(
                        key: const ValueKey('step-preview'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(
                              title: 'Dry-Run Validation Preview',
                              subtitle:
                                  '$validCount valid row(s) ready • $errorCount error(s) blocked',
                              trailing: Wrap(
                                spacing: 10,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => setState(() => _step = 1),
                                    child: const Text('Remap Columns'),
                                  ),
                                  TickActionButton(
                                    label: 'Commit $validCount Valid Row(s)',
                                    loadingLabel: 'Committing…',
                                    successLabel: 'Committed',
                                    icon: Icons.cloud_upload_outlined,
                                    onPressed: validCount == 0
                                        ? null
                                        : () => _commitValid(products),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            GlidingTabBar<String>(
                              selectedValue: _previewFilter,
                              onChanged: (v) =>
                                  setState(() => _previewFilter = v),
                              items: [
                                GlidingTabItem(
                                    value: 'all',
                                    label: 'All',
                                    badgeCount: _preview.length),
                                GlidingTabItem(
                                    value: 'valid',
                                    label: 'Valid',
                                    badgeCount: validCount),
                                GlidingTabItem(
                                    value: 'errors',
                                    label: 'Errors',
                                    badgeCount: errorCount),
                              ],
                            ),
                            const SizedBox(height: 12),
                            for (final row in filteredPreview.take(120))
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom:
                                        BorderSide(color: tokens.borderSubtle),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    StatusPill(
                                      label: row.severity ==
                                              ValidationSeverity.error
                                          ? 'Error'
                                          : (row.severity ==
                                                  ValidationSeverity.warning
                                              ? 'Warning'
                                              : 'Matched'),
                                      tone: row.severity ==
                                              ValidationSeverity.error
                                          ? StatusTone.danger
                                          : (row.severity ==
                                                  ValidationSeverity.warning
                                              ? StatusTone.warning
                                              : StatusTone.success),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Row ${row.rowNumber}: ${row.name.isNotEmpty ? row.name : row.barcode} • Qty ${row.quantity}${row.batchNumber.isNotEmpty ? " • Batch ${row.batchNumber}" : ""}${row.expiryDate != null ? " • Exp ${Formatters.dateOnly(row.expiryDate)}" : ""}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600),
                                          ),
                                          if (row.messages.isNotEmpty)
                                            Text(
                                              row.messages.join(' | '),
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: row.severity ==
                                                        ValidationSeverity.error
                                                    ? tokens.danger
                                                    : tokens.inkSecondary,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
