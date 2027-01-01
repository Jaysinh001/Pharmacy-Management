import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/formatters.dart';
import '../models/sale_record.dart';
import '../models/store_config.dart';

class ReceiptPdfService {
  static Future<Uint8List> buildSaleReceiptPdf({
    required SaleRecord sale,
    required StoreConfig config,
    String paymentMode = 'Cash',
    String customerPhone = '',
    String doctorName = '',
    bool hasRxItems = false,
  }) async {
    final doc = pw.Document();
    final storeTitle = config.pharmacyName.isNotEmpty
        ? config.pharmacyName
        : 'Pharmacy Tax & Cash Memo';

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      storeTitle,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal900,
                      ),
                    ),
                    if (config.address.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        config.address,
                        textAlign: pw.TextAlign.center,
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                    if (config.form20Number.isNotEmpty ||
                        config.form21Number.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Form 20: ${config.form20Number} | Form 21: ${config.form21Number}',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Bill No: ${sale.saleNumber}',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    Formatters.dateTime(sale.createdAt),
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Payment: $paymentMode',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                  pw.Text(
                    'Billed by: ${sale.soldByName.isNotEmpty ? sale.soldByName : sale.soldByRole}',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ),
              if (customerPhone.trim().isNotEmpty ||
                  doctorName.trim().isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    if (customerPhone.trim().isNotEmpty)
                      pw.Text(
                        'Patient/Phone: ${customerPhone.trim()}',
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    if (doctorName.trim().isNotEmpty)
                      pw.Text(
                        'Prescriber: ${doctorName.trim()}',
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                  ],
                ),
              ],
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder.symmetric(
                  inside: const pw.BorderSide(
                    color: PdfColors.grey300,
                    width: 0.5,
                  ),
                  outside: const pw.BorderSide(
                    color: PdfColors.grey400,
                    width: 0.8,
                  ),
                ),
                headerStyle: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey200,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8.5),
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                },
                headers: const ['Medicine', 'Batch', 'Qty', 'Rate', 'Amount'],
                data: [
                  for (final item in sale.items)
                    [
                      item.productName,
                      item.batchNumber,
                      '${item.qty}',
                      item.unitPtc.toStringAsFixed(2),
                      item.lineTotal.toStringAsFixed(2),
                    ],
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.teal50,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TOTAL (${sale.items.fold<int>(0, (a, b) => a + b.qty)} units)',
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'INR ${sale.totalAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 11.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal900,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Spacer(),
              if (hasRxItems)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Text(
                    'Prescription medicines dispensed against verified prescription.',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.amber900,
                    ),
                  ),
                ),
              if (config.pharmacist.name.isNotEmpty)
                pw.Text(
                  'Pharmacist: ${config.pharmacist.name} (Reg: ${config.pharmacist.registrationNumber})',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }
}
