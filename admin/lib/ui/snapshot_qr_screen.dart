import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/app_theme.dart';
import '../core/firebase_config.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/store_config.dart';
import '../services/qr_pdf_service.dart';
import '../services/snapshot_service.dart';
import '../state/admin_data_store.dart';
import 'widgets/motion_primitives.dart';
import 'widgets/status_badges.dart';

class SnapshotQrScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;
  final AdminDataStore dataStore;

  const SnapshotQrScreen({
    super.key,
    required this.user,
    required this.storeConfig,
    required this.dataStore,
  });

  @override
  State<SnapshotQrScreen> createState() => _SnapshotQrScreenState();
}

class _SnapshotQrScreenState extends State<SnapshotQrScreen> {
  final _snapshotService = SnapshotService();
  late final TextEditingController _urlCtrl;
  SignageFormat _format = SignageFormat.a4Poster;

  @override
  void initState() {
    super.initState();
    final defaultUrl = FirebaseConfig.projectId.isNotEmpty
        ? 'https://${FirebaseConfig.projectId}.web.app'
        : 'https://example.web.app';
    _urlCtrl = TextEditingController(text: defaultUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<bool> _publishSnapshot() async {
    try {
      final meta = await _snapshotService.publishPublicSnapshot(
        storeConfig: widget.storeConfig,
        actor: widget.user,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Published snapshot v${meta.version} (${meta.totalProducts} products in ${meta.chunkCount} chunk(s)).',
            ),
          ),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Snapshot publish failed: $e')),
        );
      }
      return false;
    }
  }

  Future<bool> _copyUrl() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return false;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Copied $url to clipboard.')),
      );
    }
    return true;
  }

  Future<bool> _printOrDownloadQrPoster() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return false;
    await Printing.layoutPdf(
      name: 'pharmacy-counter-qr-${_format.name}.pdf',
      onLayout: (_) => QrPdfService.buildCounterSignagePdf(
        config: widget.storeConfig,
        websiteUrl: url,
        format: _format,
      ),
    );
    return true;
  }

  void _openFullScreenSignageCurtain(BuildContext context) {
    final cleanUrl = _urlCtrl.text.trim().isEmpty
        ? 'https://example.web.app'
        : _urlCtrl.text.trim();

    showCurtainSheet(
      context: context,
      title: 'Counter QR Signage Preview',
      subtitle: '${_format.label} • UP Circular FSDA/OC/2026-27/3208',
      width: 540,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _ModernCounterQrCard(
            config: widget.storeConfig,
            websiteUrl: cleanUrl,
            format: _format,
            large: true,
          ),
          const SizedBox(height: 16),
          TickActionButton(
            label: 'Print / Save ${_format.label} PDF',
            loadingLabel: 'Generating PDF…',
            successLabel: 'PDF Ready',
            icon: Icons.print_outlined,
            onPressed: _printOrDownloadQrPoster,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.storeConfig;
    final tokens = context.pharmacyColors;

    return AnimatedBuilder(
      animation: widget.dataStore,
      builder: (context, _) {
        final meta = widget.dataStore.snapshotMeta;
        final products = widget.dataStore.products;
        final active = products.where((p) => p.isActive).toList();
        final inStock = active.where((p) => p.totalSellableStock > 10).length;
        final lowStock = active
            .where((p) => p.totalSellableStock > 0 && p.totalSellableStock <= 10)
            .length;
        final outStock = active.where((p) => p.totalSellableStock <= 0).length;
        final cleanUrl = _urlCtrl.text.trim().isEmpty
            ? 'https://example.web.app'
            : _urlCtrl.text.trim();

        return ShrinkingHeadlineScaffold(
          title: 'Snapshot & QR',
          subtitle:
              'Publish compact weekly stock chunks for 24–48h IndexedDB customer caching & print counter signage',
          body: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;

              final leftPane = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GrowingCard(
                    staggerIndex: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DrawnUnderline(
                                child: Text(
                                  'Weekly Stock Snapshot',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                            ),
                            StatusPill(
                              label:
                                  meta != null ? 'v${meta.version}' : 'Unpublished',
                              tone: meta != null
                                  ? StatusTone.success
                                  : StatusTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          meta != null
                              ? 'Last published: ${Formatters.dateTime(meta.updatedAt)} by ${meta.publishedByName.isNotEmpty ? meta.publishedByName : "Staff"} • ${meta.totalProducts} products across ${meta.chunkCount} chunk(s).'
                              : 'No public stock snapshot has been published yet.',
                          style: TextStyle(
                              fontSize: 13.5, color: tokens.inkSecondary),
                        ),
                        const SizedBox(height: 16),
                        TickActionButton(
                          label: 'Publish Snapshot Now',
                          loadingLabel: 'Compiling Chunks…',
                          successLabel: 'Snapshot Live',
                          icon: Icons.publish_rounded,
                          onPressed: _publishSnapshot,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GrowingCard(
                    staggerIndex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Live Catalog Readiness',
                          subtitle:
                              'Counts reflect non-expired sellable batches at publish time',
                        ),
                        const SizedBox(height: 14),
                        _SnapshotStatRow(
                          label: 'Active medicines to publish',
                          value: '${active.length}',
                          tone: StatusTone.info,
                        ),
                        _SnapshotStatRow(
                          label: 'Healthy stock (> 10 units)',
                          value: '$inStock',
                          tone: StatusTone.success,
                        ),
                        _SnapshotStatRow(
                          label: 'Low stock (1–10 units)',
                          value: '$lowStock',
                          tone: StatusTone.warning,
                        ),
                        _SnapshotStatRow(
                          label: 'Out of stock (shown as Out of Stock)',
                          value: '$outStock',
                          tone: StatusTone.danger,
                        ),
                        _SnapshotStatRow(
                          label: 'Customer browser cache TTL',
                          value: '${cfg.snapshotCacheHours} hours',
                          tone: StatusTone.neutral,
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final rightPane = GrowingCard(
                staggerIndex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      title: 'Counter QR Signage',
                      subtitle: 'UP Circular FSDA/OC/2026-27/3208 display card',
                      trailing: OutlinedButton.icon(
                        onPressed: () => _openFullScreenSignageCurtain(context),
                        icon: const Icon(Icons.open_in_full_rounded, size: 16),
                        label: const Text('Expand'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _urlCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Public Customer Website URL',
                              prefixIcon: Icon(Icons.language_rounded),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TickActionButton(
                          outlined: true,
                          icon: Icons.copy_rounded,
                          label: 'Copy',
                          successLabel: 'Copied',
                          onPressed: _copyUrl,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GlidingTabBar<SignageFormat>(
                      expand: true,
                      selectedValue: _format,
                      onChanged: (v) => setState(() => _format = v),
                      items: const [
                        GlidingTabItem(
                          value: SignageFormat.a4Poster,
                          label: 'A4 Poster',
                          icon: Icons.description_outlined,
                        ),
                        GlidingTabItem(
                          value: SignageFormat.a5Standee,
                          label: 'A5 Standee',
                          icon: Icons.tablet_android_outlined,
                        ),
                        GlidingTabItem(
                          value: SignageFormat.counterSticker,
                          label: '4×6 Sticker',
                          icon: Icons.sticky_note_2_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    GreyShapesBackdrop(
                      borderRadius: 18,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Center(
                          child: _ModernCounterQrCard(
                            config: cfg,
                            websiteUrl: cleanUrl,
                            format: _format,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TickActionButton(
                      label: 'Print / Save ${_format.label} PDF',
                      loadingLabel: 'Generating PDF…',
                      successLabel: 'PDF Ready',
                      icon: Icons.print_outlined,
                      onPressed: _printOrDownloadQrPoster,
                    ),
                  ],
                ),
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: leftPane),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: rightPane),
                  ],
                );
              }
              return Column(
                children: [
                  leftPane,
                  const SizedBox(height: 16),
                  rightPane,
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ModernCounterQrCard extends StatelessWidget {
  final StoreConfig config;
  final String websiteUrl;
  final SignageFormat format;
  final bool large;

  const _ModernCounterQrCard({
    required this.config,
    required this.websiteUrl,
    required this.format,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final storeName =
        config.pharmacyName.isEmpty ? 'Pharmacy Stock Portal' : config.pharmacyName;

    return Container(
      constraints: BoxConstraints(maxWidth: large ? 440 : 370),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.borderSubtle, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Architectural Brand Header Band
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primary,
                  Color.lerp(scheme.primary, scheme.secondary, 0.35)!,
                ],
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'LIVE STOCK PORTAL • FSDA/OC/2026-27/3208',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  storeName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: large ? 20 : 17.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (config.registeredName.isNotEmpty ||
                    config.address.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (config.registeredName.isNotEmpty) config.registeredName,
                      if (config.address.isNotEmpty) config.address,
                    ].join(' • '),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Hero QR Focal Stage with Corner Framing Brackets
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              children: [
                Text(
                  'SCAN TO CHECK MEDICINE STOCK',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: tokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Instant search by medicine, generic salt & live availability',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: tokens.inkSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens.surfaceSubtle,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: tokens.borderSubtle),
                  ),
                  child: CustomPaint(
                    painter: _CornerBracketPainter(color: scheme.primary),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: LayoutBuilder(
                        builder: (context, qrConstraints) {
                          final maxQ = large ? 210.0 : 172.0;
                          final qrSize =
                              qrConstraints.maxWidth.clamp(110.0, maxQ);
                          return QrImageView(
                            data: websiteUrl,
                            version: QrVersions.auto,
                            size: qrSize,
                            backgroundColor: Colors.white,
                            eyeStyle: QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: scheme.primary,
                            ),
                            dataModuleStyle: QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: tokens.inkPrimary,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.link_rounded, size: 14, color: scheme.primary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          websiteUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _MiniStepPill(label: '1. Camera', color: scheme.primary),
                    _MiniStepPill(label: '2. Scan QR', color: scheme.primary),
                    _MiniStepPill(label: '3. Search', color: scheme.primary),
                  ],
                ),
              ],
            ),
          ),

          // Structured Regulatory Footer
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: tokens.surfaceSubtle,
              border: Border(top: BorderSide(color: tokens.borderSubtle)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LICENCE DETAILS',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Form 20: ${config.form20Number.isEmpty ? "—" : config.form20Number}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          Text(
                            'Form 21: ${config.form21Number.isEmpty ? "—" : config.form21Number}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'PHARMACIST (${config.storeMode.toUpperCase()})',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            config.pharmacist.name.isEmpty
                                ? '—'
                                : config.pharmacist.name,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          Text(
                            'UPPC: ${config.pharmacist.registrationNumber.isEmpty ? "—" : config.pharmacist.registrationNumber}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: tokens.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Rx Notice: Prescription medicines require a valid prescription at the counter.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: tokens.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStepPill extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniStepPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  final Color color;

  _CornerBracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const len = 16.0;
    const inset = -4.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, inset + len)
        ..lineTo(inset, inset)
        ..lineTo(inset + len, inset),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, inset)
        ..lineTo(size.width - inset, inset)
        ..lineTo(size.width - inset, inset + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, size.height - inset - len)
        ..lineTo(inset, size.height - inset)
        ..lineTo(inset + len, size.height - inset),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter old) => old.color != color;
}

class _SnapshotStatRow extends StatelessWidget {
  final String label;
  final String value;
  final StatusTone tone;

  const _SnapshotStatRow({
    required this.label,
    required this.value,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13.5)),
          ),
          const SizedBox(width: 10),
          StatusPill(label: value, tone: tone),
        ],
      ),
    );
  }
}
