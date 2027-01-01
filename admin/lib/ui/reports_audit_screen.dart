import 'package:flutter/material.dart';
import '../core/file_downloader.dart';
import '../core/formatters.dart';
import '../models/audit_log_entry.dart';
import '../models/sale_record.dart';
import '../services/reports_service.dart';

class ReportsAuditScreen extends StatefulWidget {
  const ReportsAuditScreen({super.key});

  @override
  State<ReportsAuditScreen> createState() => _ReportsAuditScreenState();
}

class _ReportsAuditScreenState extends State<ReportsAuditScreen>
    with SingleTickerProviderStateMixin {
  final _reportsService = ReportsService();
  late final TabController _tabCtrl;

  String _selectedMonth = Formatters.monthKey(DateTime.now());
  String _auditFilter = '';
  bool _loadingSales = false;
  bool _loadingLogs = false;
  bool _exportingBackup = false;

  List<SaleRecord> _sales = const [];
  List<AuditLogEntry> _logs = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadSales();
    _loadLogs();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  List<String> _recentMonthKeys() {
    final now = DateTime.now();
    return List.generate(12, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return Formatters.monthKey(d);
    });
  }

  Future<void> _loadSales() async {
    setState(() {
      _loadingSales = true;
      _error = null;
    });
    try {
      final list = await _reportsService.fetchSalesByMonth(_selectedMonth);
      if (mounted) setState(() => _sales = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingSales = false);
    }
  }

  Future<void> _loadLogs() async {
    setState(() => _loadingLogs = true);
    try {
      final list = await _reportsService.fetchAuditLogs(
        actionType: _auditFilter.isEmpty ? null : _auditFilter,
      );
      if (mounted) setState(() => _logs = list);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingLogs = false);
    }
  }

  Future<void> _exportJsonBackup() async {
    setState(() => _exportingBackup = true);
    try {
      final jsonText = await _reportsService.buildFullJsonBackup();
      final ok = await downloadTextFile(
        filename: 'pharmacy-backup-${DateTime.now().millisecondsSinceEpoch}.json',
        content: jsonText,
        mimeType: 'application/json;charset=utf-8',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'Full JSON backup downloaded.'
                : 'Backup generated (${jsonText.length} bytes). Web browser download only.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingBackup = false);
    }
  }

  Future<void> _exportSalesCsv() async {
    final csvText = ReportsService.buildSalesCsv(_sales);
    await downloadTextFile(
      filename: 'sales-$_selectedMonth.csv',
      content: csvText,
      mimeType: 'text/csv;charset=utf-8',
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = ReportsService.summarizeMonth(_selectedMonth, _sales);

    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.payments_outlined), text: 'Monthly Revenue & Sales'),
            Tab(icon: Icon(Icons.history), text: 'Audit Logs'),
            Tab(icon: Icon(Icons.download_outlined), text: 'Local Backup Export'),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              // Tab 1: Monthly Revenue & Sales History
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedMonth,
                          decoration: const InputDecoration(labelText: 'Month'),
                          items: _recentMonthKeys()
                              .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedMonth = v);
                              _loadSales();
                            }
                          },
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _loadSales,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _sales.isEmpty ? null : _exportSalesCsv,
                        icon: const Icon(Icons.table_view_outlined),
                        label: const Text('Export Month CSV'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _StatBox(
                        label: 'Monthly Revenue',
                        value: Formatters.currency(summary.totalRevenue),
                      ),
                      _StatBox(label: 'Total Bills', value: '${summary.billCount}'),
                      _StatBox(
                        label: 'Units Sold',
                        value: '${summary.totalUnitsSold}',
                      ),
                      _StatBox(
                        label: 'Barcode / POS Import',
                        value:
                            '${summary.barcodeBills} / ${summary.posImportBills}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loadingSales)
                    const Center(child: CircularProgressIndicator())
                  else if (_sales.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No sales recorded for this month.'),
                      ),
                    )
                  else
                    for (final s in _sales)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ExpansionTile(
                          title: Text(
                              '${s.saleNumber} — ${Formatters.currency(s.totalAmount)}'),
                          subtitle: Text(
                            '${Formatters.dateTime(s.createdAt)} • ${s.source} • By ${s.soldByName}',
                          ),
                          children: [
                            for (final item in s.items)
                              ListTile(
                                dense: true,
                                title: Text(item.productName),
                                subtitle: Text(
                                    'Batch ${item.batchNumber} • ${item.qty} × ${Formatters.currency(item.unitPtc)}'),
                                trailing:
                                    Text(Formatters.currency(item.lineTotal)),
                              ),
                          ],
                        ),
                      ),
                ],
              ),

              // Tab 2: Audit Log Viewer
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 240,
                          child: DropdownButtonFormField<String>(
                            initialValue: _auditFilter,
                            decoration:
                                const InputDecoration(labelText: 'Action Type'),
                            items: const [
                              DropdownMenuItem(value: '', child: Text('All Actions')),
                              DropdownMenuItem(
                                  value: 'stock_add', child: Text('Stock Add')),
                              DropdownMenuItem(
                                  value: 'barcode_sale',
                                  child: Text('Barcode Sale')),
                              DropdownMenuItem(
                                  value: 'pos_import', child: Text('POS Import')),
                              DropdownMenuItem(
                                  value: 'customer_return',
                                  child: Text('Customer Return')),
                              DropdownMenuItem(
                                  value: 'supplier_return',
                                  child: Text('Supplier Return')),
                              DropdownMenuItem(
                                  value: 'expiry_writeoff',
                                  child: Text('Expiry Write-off')),
                              DropdownMenuItem(
                                  value: 'manual_adjustment',
                                  child: Text('Manual Adjustment')),
                              DropdownMenuItem(
                                  value: 'snapshot_publish',
                                  child: Text('Snapshot Publish')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _auditFilter = v);
                                _loadLogs();
                              }
                            },
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _loadLogs,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Refresh'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _loadingLogs
                        ? const Center(child: CircularProgressIndicator())
                        : _logs.isEmpty
                            ? const Center(child: Text('No audit entries found.'))
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _logs.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, idx) {
                                  final log = _logs[idx];
                                  return Card(
                                    child: ListTile(
                                      title: Text(
                                        '${log.actionType} • ${log.actorName.isNotEmpty ? log.actorName : log.actorUid} (${log.actorRole})',
                                      ),
                                      subtitle: Text(
                                        '${log.reason}\n${Formatters.dateTime(log.createdAt)}${log.beforeQty != null ? " • Stock: ${log.beforeQty} -> ${log.afterQty} (Δ ${log.quantityDelta})" : ""}',
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),

              // Tab 3: Local Backup Export
              Padding(
                padding: const EdgeInsets.all(16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Local JSON / CSV Backup Export (Spark Plan Compatible)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Download a complete local snapshot of store_config, products, batches, sales, returns, and audit_logs as JSON for your pharmacy archive.',
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _exportingBackup ? null : _exportJsonBackup,
                          icon: const Icon(Icons.download),
                          label: Text(_exportingBackup
                              ? 'Preparing Backup…'
                              : 'Download Full JSON Backup'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;

  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
