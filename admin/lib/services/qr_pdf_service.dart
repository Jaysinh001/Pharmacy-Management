import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/store_config.dart';

enum SignageFormat {
  a4Poster('A4 Poster'),
  a5Standee('A5 Standee'),
  counterSticker('4x6 Sticker');

  final String label;
  const SignageFormat(this.label);
}

class QrPdfService {
  static PdfColor _parsePdfColor(String? hex, PdfColor fallback) {
    if (hex == null) return fallback;
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final r = int.tryParse(cleaned.substring(0, 2), radix: 16);
      final g = int.tryParse(cleaned.substring(2, 4), radix: 16);
      final b = int.tryParse(cleaned.substring(4, 6), radix: 16);
      if (r != null && g != null && b != null) {
        return PdfColor(r / 255.0, g / 255.0, b / 255.0);
      }
    }
    return fallback;
  }

  static PdfColor _tint(PdfColor base, double factor) {
    return PdfColor(
      base.red + (1.0 - base.red) * factor,
      base.green + (1.0 - base.green) * factor,
      base.blue + (1.0 - base.blue) * factor,
    );
  }

  static PdfColor _shade(PdfColor base, double factor) {
    return PdfColor(
      base.red * (1.0 - factor),
      base.green * (1.0 - factor),
      base.blue * (1.0 - factor),
    );
  }

  static Future<Uint8List> buildCounterSignagePdf({
    required StoreConfig config,
    required String websiteUrl,
    SignageFormat format = SignageFormat.a4Poster,
  }) async {
    final doc = pw.Document();
    final brand = _parsePdfColor(
      config.theme.primaryColor,
      const PdfColor(0.059, 0.463, 0.431), // #0F766E
    );
    final brandDark = _shade(brand, 0.25);
    final brandSoft = _tint(brand, 0.90);
    final slateInk = const PdfColor(0.059, 0.090, 0.165); // #0F172A
    final slateMuted = const PdfColor(0.392, 0.455, 0.545); // #64748B
    final borderLight = const PdfColor(0.886, 0.910, 0.941); // #E2E8F0
    final surfaceSubtle = const PdfColor(0.969, 0.976, 0.984); // #F7F9FB

    final pageFormat = switch (format) {
      SignageFormat.a4Poster => PdfPageFormat.a4,
      SignageFormat.a5Standee => PdfPageFormat.a5,
      SignageFormat.counterSticker =>
        const PdfPageFormat(4 * PdfPageFormat.inch, 6 * PdfPageFormat.inch),
    };

    final compact = format != SignageFormat.a4Poster;
    final qrSize = switch (format) {
      SignageFormat.a4Poster => 210.0,
      SignageFormat.a5Standee => 148.0,
      SignageFormat.counterSticker => 122.0,
    };

    final outerMargin = switch (format) {
      SignageFormat.a4Poster => 26.0,
      SignageFormat.a5Standee => 16.0,
      SignageFormat.counterSticker => 12.0,
    };

    final storeName = config.pharmacyName.isEmpty
        ? 'Pharmacy Stock Portal'
        : config.pharmacyName;
    final cleanUrl =
        websiteUrl.trim().isEmpty ? 'https://example.web.app' : websiteUrl.trim();

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.all(outerMargin),
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(18),
              border: pw.Border.all(color: borderLight, width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                // Architectural Brand Header Band
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: compact ? 16 : 26,
                    vertical: compact ? 14 : 22,
                  ),
                  decoration: pw.BoxDecoration(
                    color: brand,
                    borderRadius: const pw.BorderRadius.vertical(
                      top: pw.Radius.circular(16),
                    ),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          color: brandDark,
                          borderRadius: pw.BorderRadius.circular(999),
                        ),
                        child: pw.Text(
                          'LIVE MEDICINE STOCK PORTAL  |  FSDA/OC/2026-27/3208',
                          style: pw.TextStyle(
                            fontSize: compact ? 6.5 : 8.5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.6,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: compact ? 8 : 12),
                      pw.Text(
                        storeName,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: compact ? 16 : 24,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      if (config.registeredName.isNotEmpty ||
                          config.address.isNotEmpty) ...[
                        pw.SizedBox(height: 4),
                        pw.Text(
                          [
                            if (config.registeredName.isNotEmpty)
                              config.registeredName,
                            if (config.address.isNotEmpty) config.address,
                          ].join(' - '),
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: compact ? 7.5 : 10,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Hero QR Focal Podium
                pw.Expanded(
                  child: pw.Container(
                    padding: pw.EdgeInsets.symmetric(
                      horizontal: compact ? 14 : 28,
                      vertical: compact ? 10 : 18,
                    ),
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text(
                          'SCAN TO CHECK MEDICINE AVAILABILITY',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: compact ? 9.5 : 13.5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.5,
                            color: slateInk,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Search medicines, generic salts & real-time stock quantities',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: compact ? 7.5 : 10.5,
                            color: slateMuted,
                          ),
                        ),
                        pw.SizedBox(height: compact ? 10 : 18),
                        pw.Container(
                          padding: pw.EdgeInsets.all(compact ? 12 : 18),
                          decoration: pw.BoxDecoration(
                            color: surfaceSubtle,
                            borderRadius: pw.BorderRadius.circular(18),
                            border: pw.Border.all(color: borderLight, width: 1.2),
                          ),
                          child: pw.Container(
                            padding: pw.EdgeInsets.all(compact ? 8 : 12),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              borderRadius: pw.BorderRadius.circular(12),
                              border: pw.Border.all(color: brand, width: 2.2),
                            ),
                            child: pw.BarcodeWidget(
                              barcode: pw.Barcode.qrCode(),
                              data: cleanUrl,
                              width: qrSize,
                              height: qrSize,
                              color: slateInk,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: compact ? 8 : 14),
                        pw.Container(
                          padding: pw.EdgeInsets.symmetric(
                            horizontal: compact ? 10 : 16,
                            vertical: compact ? 5 : 7,
                          ),
                          decoration: pw.BoxDecoration(
                            color: brandSoft,
                            borderRadius: pw.BorderRadius.circular(999),
                            border: pw.Border.all(color: brand, width: 0.8),
                          ),
                          child: pw.Text(
                            cleanUrl,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              fontSize: compact ? 8.5 : 12,
                              fontWeight: pw.FontWeight.bold,
                              color: brandDark,
                            ),
                          ),
                        ),
                        if (!compact) ...[
                          pw.SizedBox(height: 14),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            children: [
                              _pdfStepBadge('1. Open Camera', brandSoft, brandDark),
                              pw.SizedBox(width: 8),
                              _pdfStepBadge('2. Scan QR Code', brandSoft, brandDark),
                              pw.SizedBox(width: 8),
                              _pdfStepBadge('3. Search Medicine', brandSoft, brandDark),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Structured Regulatory Footer
                pw.Divider(height: 1, thickness: 1, color: borderLight),
                pw.Container(
                  padding: pw.EdgeInsets.all(compact ? 10 : 18),
                  decoration: pw.BoxDecoration(
                    color: surfaceSubtle,
                    borderRadius: const pw.BorderRadius.vertical(
                      bottom: pw.Radius.circular(16),
                    ),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'LICENCE & REGISTRATION',
                                  style: pw.TextStyle(
                                    fontSize: compact ? 6.5 : 8,
                                    fontWeight: pw.FontWeight.bold,
                                    letterSpacing: 0.5,
                                    color: slateMuted,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  'Holder: ${config.licenceHolderName.isEmpty ? "-" : config.licenceHolderName}',
                                  style: pw.TextStyle(
                                    fontSize: compact ? 7.5 : 9.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: slateInk,
                                  ),
                                ),
                                pw.Text(
                                  'Form 20: ${config.form20Number.isEmpty ? "-" : config.form20Number}  |  Form 21: ${config.form21Number.isEmpty ? "-" : config.form21Number}',
                                  style: pw.TextStyle(
                                    fontSize: compact ? 7 : 9,
                                    color: slateInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text(
                                  'REGISTERED PHARMACIST (${config.storeMode.toUpperCase()})',
                                  style: pw.TextStyle(
                                    fontSize: compact ? 6.5 : 8,
                                    fontWeight: pw.FontWeight.bold,
                                    letterSpacing: 0.5,
                                    color: slateMuted,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  config.pharmacist.name.isEmpty
                                      ? '-'
                                      : config.pharmacist.name,
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    fontSize: compact ? 7.5 : 9.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: slateInk,
                                  ),
                                ),
                                pw.Text(
                                  'UPPC Reg: ${config.pharmacist.registrationNumber.isEmpty ? "-" : config.pharmacist.registrationNumber}',
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    fontSize: compact ? 7 : 9,
                                    color: slateInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: compact ? 6 : 10),
                      pw.Container(
                        padding: pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: compact ? 4 : 6,
                        ),
                        decoration: pw.BoxDecoration(
                          color: const PdfColor(0.996, 0.953, 0.780),
                          borderRadius: pw.BorderRadius.circular(8),
                        ),
                        child: pw.Text(
                          'Rx Notice: Medicines marked Prescription Required need a valid medical prescription at the counter.',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: compact ? 6.5 : 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: const PdfColor(0.573, 0.251, 0.055),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfStepBadge(
    String text,
    PdfColor bg,
    PdfColor fg,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(999),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }
}
