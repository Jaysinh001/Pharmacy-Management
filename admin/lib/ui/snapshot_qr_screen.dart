import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/firebase_config.dart';
import '../core/formatters.dart';
import '../models/app_user.dart';
import '../models/store_config.dart';
import '../services/qr_pdf_service.dart';
import '../services/snapshot_service.dart';

class SnapshotQrScreen extends StatefulWidget {
  final AppUser user;
  final StoreConfig storeConfig;

  const SnapshotQrScreen({
    super.key,
    required this.user,
    required this.storeConfig,
  });

  @override
  State<SnapshotQrScreen> createState() => _SnapshotQrScreenState();
}

class _SnapshotQrScreenState extends State<SnapshotQrScreen> {
  final _snapshotService = SnapshotService();
  late final TextEditingController _urlCtrl;
  bool _publishing = false;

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

  Future<void> _publishSnapshot() async {
    setState(() => _publishing = true);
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Snapshot publish failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _printOrDownloadQrPoster() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    await Printing.layoutPdf(
      name: 'pharmacy-counter-qr-signage.pdf',
      onLayout: (_) => QrPdfService.buildCounterSignagePdf(
        config: widget.storeConfig,
        websiteUrl: url,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.storeConfig;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: StreamBuilder<PublicSnapshotMeta?>(
              stream: _snapshotService.streamSnapshotMeta(),
              builder: (context, snap) {
                final meta = snap.data;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Public Weekly Stock Snapshot Publisher',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Compiles all active products and non-expired batch quantities into compact Firestore chunks for the 24–48h IndexedDB customer cache.',
                    ),
                    const SizedBox(height: 12),
                    if (meta != null)
                      Text(
                        'Current Version: v${meta.version} • Products: ${meta.totalProducts} • Chunks: ${meta.chunkCount} • Mode: ${meta.storeMode} • Last Updated: ${Formatters.dateTime(meta.updatedAt)}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      )
                    else
                      const Text('No public stock snapshot published yet.'),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _publishing ? null : _publishSnapshot,
                      icon: _publishing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.publish),
                      label: Text(_publishing
                          ? 'Publishing Snapshot…'
                          : 'Publish Public Stock Snapshot Now'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Counter QR Signage Generator (UP Circular FSDA/OC/2026-27/3208)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _urlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Public Customer Website URL',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _printOrDownloadQrPoster,
                      icon: const Icon(Icons.print),
                      label: const Text('Print / Save PDF Poster'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.teal.shade700, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          cfg.pharmacyName.isEmpty
                              ? 'Pharmacy Stock Portal'
                              : cfg.pharmacyName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Scan to Check Medicine Stock & Availability',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Colors.black54),
                        ),
                        const SizedBox(height: 14),
                        QrImageView(
                          data: _urlCtrl.text.trim().isEmpty
                              ? 'https://example.web.app'
                              : _urlCtrl.text.trim(),
                          version: QrVersions.auto,
                          size: 200,
                          backgroundColor: Colors.white,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _urlCtrl.text.trim(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.teal,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Form 20: ${cfg.form20Number} | Form 21: ${cfg.form21Number}\nPharmacist: ${cfg.pharmacist.name} (${cfg.pharmacist.registrationNumber})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
