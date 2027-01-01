import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/file_downloader.dart';
import '../core/formatters.dart';
import '../models/audit_log_entry.dart';
import '../models/inventory_batch.dart';
import '../models/sale_record.dart';
import '../services/reports_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class ReportsAuditScreen extends StatefulWidget {
  final AdminDataStore dataStore;

  const ReportsAuditScreen({super.key, required this.dataStore});

  @override
  State<ReportsAuditScreen> createState() => _ReportsAuditScreenState();
}

class _ReportsAuditScreenState extends State<ReportsAuditScreen> {
  final _reportsService = ReportsService();

  int _activeTab = 0;
  String _selectedMonth = Formatters.monthKey(DateTime.now());
  String _auditFilter = '';
  String _auditSearch = '';
  bool _loadingSales = false;
  bool _loadingLogs = false;

  List<SaleRecord> _sales = const [];
  List<AuditLogEntry> _logs = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSales();
    _loadLogs();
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

  Future<bool> _exportJsonBackup() async {
    try {
      final jsonText = await _reportsService.buildFullJsonBackup();
      final ok = await downloadTextFile(
        filename:
            'pharmacy-backup-${DateTime.now().millisecondsSinceEpoch}.json',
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
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup export failed: $e')),
        );
      }
      return false;
    }
  }

  Future<bool> _exportSalesCsv() async {
    final csvText = ReportsService.buildSalesCsv(_sales);
    await downloadTextFile(
      filename: 'sales-$_selectedMonth.csv',
      content: csvText,
      mimeType: 'text/csv;charset=utf-8',
    );
    return true;
  }

  Future<bool> _exportAuditCsv(List<AuditLogEntry> logs) async {
    final buf = StringBuffer();
    buf.writeln(
        'Timestamp,Action,Actor,Role,ProductId,BatchId,Delta,Before,After,Reason');
    for (final l in logs) {
      buf.writeln([
        l.createdAt.toIso8601String(),
        l.actionType,
        l.actorName,
        l.actorRole,
        l.productId ?? '',
        l.batchId ?? '',
        l.quantityDelta ?? '',
        l.beforeQty ?? '',
        l.afterQty ?? '',
        l.reason,
      ].map(Formatters.csvCell).join(','));
    }
    await downloadTextFile(
      filename: 'audit-logs-${DateTime.now().millisecondsSinceEpoch}.csv',
      content: buf.toString(),
      mimeType: 'text/csv;charset=utf-8',
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;

    return ShrinkingHeadlineScaffold(
      title: 'Reports & Backup',
      subtitle:
          'Admin-only revenue analytics, stock valuation, immutable audit logs & local JSON backup',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlidingTabBar<int>(
            expand: true,
            selectedValue: _activeTab,
            onChanged: (v) => setState(() => _activeTab = v),
            items: const [
              GlidingTabItem(
                value: 0,
                label: 'Sales & Revenue',
                icon: Icons.payments_outlined,
              ),
              GlidingTabItem(
                value: 1,
                label: 'Stock & Expiry Loss',
                icon: Icons.inventory_2_outlined,
              ),
              GlidingTabItem(
                value: 2,
                label: 'Audit Logs',
                icon: Icons.history_rounded,
              ),
              GlidingTabItem(
                value: 3,
                label: 'Backup & Export',
                icon: Icons.cloud_download_outlined,
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            GrowingCard(
              highlight: true,
              child: Text(_error!, style: TextStyle(color: tokens.danger)),
            ),
          ],
          const SizedBox(height: 18),
          PageSlideSwitcher(
            activeIndex: _activeTab,
            child: switch (_activeTab) {
              0 => _buildSalesTab(context),
              1 => _buildValuationTab(context),
              2 => _buildAuditTab(context),
              _ => _buildBackupTab(context),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSalesTab(BuildContext context) {
    final tokens = context.pharmacyColors;
    final summary = ReportsService.summarizeMonth(_selectedMonth, _sales);

    // Compute top selling medicines from _sales
    final topMap = <String, ({int qty, double rev})>{};
    for (final s in _sales) {
      for (final item in s.items) {
        final cur = topMap[item.productName] ?? (qty: 0, rev: 0.0);
        topMap[item.productName] = (
          qty: cur.qty + item.qty,
          rev: cur.rev + item.lineTotal,
        );
      }
    }
    final topProducts = topMap.entries.toList()
      ..sort((a, b) => b.value.rev.compareTo(a.value.rev));

    return Column(
      key: const ValueKey('tab-sales'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrowingCard(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final dropW = w < 460 ? w : 200.0;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: dropW,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedMonth,
                      decoration: const InputDecoration(labelText: 'Month'),
                      items: _recentMonthKeys()
                          .map(
                              (m) => DropdownMenuItem(value: m, child: Text(m)))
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
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh'),
                  ),
                  TickActionButton(
                    outlined: true,
                    icon: Icons.table_view_outlined,
                    label: 'Export Month CSV',
                    successLabel: 'Exported',
                    onPressed: _sales.isEmpty ? null : _exportSalesCsv,
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final cols = w >= 880 ? 4 : (w >= 540 ? 2 : 1);
            final cardW = (w - (cols - 1) * 14) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _ReportStatCard(
                  staggerIndex: 0,
                  width: cardW,
                  label: 'Monthly Revenue',
                  value: Formatters.currency(summary.totalRevenue),
                ),
                _ReportStatCard(
                  staggerIndex: 1,
                  width: cardW,
                  label: 'Total Bills',
                  value: '${summary.billCount}',
                ),
                _ReportStatCard(
                  staggerIndex: 2,
                  width: cardW,
                  label: 'Units Sold',
                  value: '${summary.totalUnitsSold}',
                ),
                _ReportStatCard(
                  staggerIndex: 3,
                  width: cardW,
                  label: 'Barcode / POS Import',
                  value: '${summary.barcodeBills} / ${summary.posImportBills}',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        if (_loadingSales)
          const GreyShapesSkeleton(rows: 4)
        else if (_sales.isEmpty)
          GreyShapesBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No sales recorded for $_selectedMonth.',
                  style: TextStyle(color: tokens.inkSecondary),
                ),
              ),
            ),
          )
        else ...[
          if (topProducts.isNotEmpty) ...[
            GrowingCard(
              staggerIndex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawnUnderline(
                    child: Text(
                      'Top Medicines ($_selectedMonth)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final entry in topProducts.take(6))
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        border: Border(
                            bottom: BorderSide(color: tokens.borderSubtle)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(entry.key,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ),
                          StatusPill(
                            label: '${entry.value.qty} units',
                            tone: StatusTone.neutral,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            Formatters.currency(entry.value.rev),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          GrowingCard(
            staggerIndex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Bills & Invoices',
                  subtitle: '${_sales.length} transaction(s)',
                ),
                const SizedBox(height: 10),
                for (final s in _sales)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      '${s.saleNumber} — ${Formatters.currency(s.totalAmount)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${Formatters.dateTime(s.createdAt)} • ${s.source} • By ${s.soldByName}',
                      style: TextStyle(
                          fontSize: 12.5, color: tokens.inkSecondary),
                    ),
                    children: [
                      for (final item in s.items)
                        ListTile(
                          dense: true,
                          title: Text(item.productName),
                          subtitle: Text(
                              'Batch ${item.batchNumber} • ${item.qty} × ${Formatters.currency(item.unitPtc)}'),
                          trailing: Text(
                            Formatters.currency(item.lineTotal),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildValuationTab(BuildContext context) {
    final now = DateTime.now();
    final tokens = context.pharmacyColors;

    return AnimatedBuilder(
      key: const ValueKey('tab-valuation'),
      animation: widget.dataStore,
      builder: (context, _) {
        final store = widget.dataStore;
        if (!store.productsReady || !store.batchesReady) {
          return const GreyShapesSkeleton(rows: 4);
        }
        final products = store.products;
        final batches = store.batches;
        final returns = store.recentReturns;

        final sellableBatches =
            batches.where((b) => b.isSellableAt(now)).toList();
        final costValue = sellableBatches.fold<double>(
            0.0,
            (s, b) =>
                s +
                b.quantity *
                    (b.purchasePrice > 0 ? b.purchasePrice : b.ptr));
        final retailValue = sellableBatches.fold<double>(
            0.0, (s, b) => s + b.quantity * b.ptc);
        final expiredLoss = batches
            .where((b) =>
                b.quantity > 0 &&
                (b.status == 'expired' ||
                    b.expiryBucketAt(now) == ExpiryBucket.expired))
            .fold<double>(
                0.0,
                (s, b) =>
                    s +
                    b.quantity *
                        (b.purchasePrice > 0 ? b.purchasePrice : b.ptc));
        final returnCreditTotal =
            returns.fold<double>(0.0, (s, r) => s + r.refundOrCreditAmount);

        final slowMovers = products
            .where((p) => p.isActive && p.totalSellableStock >= 50)
            .toList()
          ..sort(
              (a, b) => b.totalSellableStock.compareTo(a.totalSellableStock));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final cols = w >= 880 ? 4 : (w >= 540 ? 2 : 1);
                final cardW = (w - (cols - 1) * 14) / cols;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    _ReportStatCard(
                      staggerIndex: 0,
                      width: cardW,
                      label: 'Stock Cost Value',
                      value: Formatters.currency(costValue),
                    ),
                    _ReportStatCard(
                      staggerIndex: 1,
                      width: cardW,
                      label: 'Retail Value (PTC)',
                      value: Formatters.currency(retailValue),
                    ),
                    _ReportStatCard(
                      staggerIndex: 2,
                      width: cardW,
                      label: 'Expired Batch Exposure',
                      value: Formatters.currency(expiredLoss),
                    ),
                    _ReportStatCard(
                      staggerIndex: 3,
                      width: cardW,
                      label: 'Returns / Credits Value',
                      value: Formatters.currency(returnCreditTotal),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            GrowingCard(
              animateEntrance: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawnUnderline(
                    child: Text(
                      'High-Stock & Slow-Mover Watchlist (≥ 50 units)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (slowMovers.isEmpty)
                    Text(
                      'No overstocked products (≥ 50 units) right now.',
                      style: TextStyle(color: tokens.inkSecondary),
                    )
                  else
                    for (final p in slowMovers.take(10))
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: tokens.borderSubtle),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            StatusPill(
                              label: '${p.totalSellableStock} units',
                              tone: StatusTone.info,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              Formatters.currency(
                                  p.totalSellableStock * p.defaultPtc),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAuditTab(BuildContext context) {
    final tokens = context.pharmacyColors;
    final filteredLogs = _logs.where((l) {
      if (_auditSearch.trim().isEmpty) return true;
      final q = _auditSearch.trim().toLowerCase();
      return l.actionType.toLowerCase().contains(q) ||
          l.actorName.toLowerCase().contains(q) ||
          l.reason.toLowerCase().contains(q);
    }).toList();

    return Column(
      key: const ValueKey('tab-audit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrowingCard(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final fieldW = w < 520 ? w : 240.0;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: fieldW,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _auditFilter,
                      decoration:
                          const InputDecoration(labelText: 'Action Type'),
                      items: const [
                        DropdownMenuItem(
                            value: '', child: Text('All Actions')),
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
                  SizedBox(
                    width: fieldW,
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search reason or actor…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (v) => setState(() => _auditSearch = v),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _loadLogs,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh'),
                  ),
                  TickActionButton(
                    outlined: true,
                    icon: Icons.download_outlined,
                    label: 'Export Audit CSV',
                    successLabel: 'Exported',
                    onPressed: filteredLogs.isEmpty
                        ? null
                        : () => _exportAuditCsv(filteredLogs),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        if (_loadingLogs)
          const GreyShapesSkeleton(rows: 5)
        else if (filteredLogs.isEmpty)
          GreyShapesBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No immutable audit entries found.',
                  style: TextStyle(color: tokens.inkSecondary),
                ),
              ),
            ),
          )
        else
          Builder(builder: (context) {
            final compactLogs = MediaQuery.sizeOf(context).width < 680;
            return Column(
              children: [
                for (var i = 0; i < filteredLogs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GrowingCard(
                      animateEntrance: false,
                      padding: const EdgeInsets.all(14),
                      child: Builder(
                        builder: (context) {
                          final details = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${filteredLogs[i].actorName.isNotEmpty ? filteredLogs[i].actorName : filteredLogs[i].actorUid} (${filteredLogs[i].actorRole})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${filteredLogs[i].reason} • ${Formatters.dateTime(filteredLogs[i].createdAt)}',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: tokens.inkSecondary),
                              ),
                            ],
                          );
                          final actionPill = StatusPill(
                            label: filteredLogs[i].actionType,
                            tone: StatusTone.info,
                          );
                          final qtyPill = filteredLogs[i].beforeQty != null
                              ? StatusPill(
                                  label:
                                      '${filteredLogs[i].beforeQty} → ${filteredLogs[i].afterQty}',
                                  tone: (filteredLogs[i].quantityDelta ?? 0) >=
                                          0
                                      ? StatusTone.success
                                      : StatusTone.warning,
                                )
                              : null;

                          if (compactLogs) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [actionPill, ?qtyPill],
                                ),
                                const SizedBox(height: 8),
                                details,
                              ],
                            );
                          }

                          return Row(
                            children: [
                              actionPill,
                              const SizedBox(width: 12),
                              Expanded(child: details),
                              if (qtyPill != null) ...[
                                const SizedBox(width: 10),
                                qtyPill,
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
              ],
            );
          }),
      ],
    );
  }

  Widget _buildBackupTab(BuildContext context) {
    final tokens = context.pharmacyColors;
    return GrowingCard(
      key: const ValueKey('tab-backup'),
      child: GreyShapesBackdrop(
        borderRadius: 14,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DrawnUnderline(
                child: Text(
                  'Local JSON Archive (Firebase Spark Compatible)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Exports store_config, products, batches, sales, returns, and audit_logs into a single portable JSON file for your pharmacy archive without requiring Cloud Storage or Blaze billing.',
                style: TextStyle(color: tokens.inkSecondary),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  TickActionButton(
                    label: 'Download Full JSON Backup',
                    loadingLabel: 'Exporting Archive…',
                    successLabel: 'Downloaded',
                    icon: Icons.download_rounded,
                    onPressed: _exportJsonBackup,
                  ),
                  TickActionButton(
                    outlined: true,
                    label: 'Export Current Month Sales CSV',
                    loadingLabel: 'Preparing CSV…',
                    successLabel: 'Downloaded',
                    icon: Icons.table_chart_outlined,
                    onPressed: _sales.isEmpty ? null : _exportSalesCsv,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportStatCard extends StatelessWidget {
  final int staggerIndex;
  final double width;
  final String label;
  final String value;

  const _ReportStatCard({
    required this.staggerIndex,
    required this.width,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return SizedBox(
      width: width,
      child: GrowingCard(
        staggerIndex: staggerIndex,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: tokens.inkSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
