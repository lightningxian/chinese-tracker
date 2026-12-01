import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../constants/app_constants.dart';
import 'report_pdf_fonts.dart';

/// The words on the receipt, in the reader's language (owner 2026-12-01).
class ReceiptLabels {
  const ReceiptLabels({
    required this.title,
    required this.number,
    required this.datePaid,
    required this.student,
    required this.item,
    required this.sessions,
    required this.method,
    required this.amount,
    required this.status,
    required this.paid,
    required this.footer,
  });

  final String title;
  final String number;
  final String datePaid;
  final String student;
  final String item;
  final String sessions;
  final String method;
  final String amount;
  final String status;
  final String paid;
  final String footer;
}

/// What the receipt shows about one paid invoice.
class ReceiptData {
  const ReceiptData({
    required this.invoiceNumber,
    required this.paidAt,
    required this.studentName,
    required this.item,
    required this.sessions,
    required this.method,
    required this.amount,
  });

  final String invoiceNumber;
  final DateTime? paidAt;
  final String studentName;
  final String item;
  final int sessions;
  final String method;
  final int amount;
}

/// Owner 2026-12-01: a payment receipt (A4, one page) for a paid invoice,
/// for the student or parent to keep. Built on the device; nothing is sent.
abstract final class PaymentReceiptPdf {
  static Future<Uint8List> build(
    ReceiptData data,
    ReceiptLabels labels, {
    String locale = 'id_ID',
  }) async {
    final theme = await ReportPdfFonts.loadTheme();
    final money = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final date = data.paidAt == null
        ? '—'
        : DateFormat('d MMMM yyyy, HH:mm', locale).format(data.paidAt!.toLocal());
    const green = PdfColor.fromInt(0xFF2F6F62);

    pw.Widget row(String label, String value, {bool strong = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 6),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 150,
                child: pw.Text(label,
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
              ),
              pw.Expanded(
                child: pw.Text(value,
                    style: pw.TextStyle(
                        fontSize: strong ? 15 : 12,
                        fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal)),
              ),
            ],
          ),
        );

    final doc = pw.Document(theme: theme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(48, 48, 48, 40),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(AppConstants.brandNameChinese,
                          style: const pw.TextStyle(
                              fontSize: 20, fontWeight: pw.FontWeight.bold, color: green)),
                      pw.Text(AppConstants.brandName,
                          style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(labels.title,
                        style: const pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text('${labels.number}: ${data.invoiceNumber}',
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Divider(color: PdfColors.grey400, thickness: 0.8),
            pw.SizedBox(height: 10),
            row(labels.datePaid, date),
            row(labels.student, data.studentName),
            row(labels.item, data.item),
            if (data.sessions > 0) row(labels.sessions, '${data.sessions}'),
            row(labels.method, data.method),
            row(labels.status, labels.paid),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFE6F0EB),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(labels.amount,
                        style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey800)),
                  ),
                  pw.Text(money.format(data.amount),
                      style: const pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold, color: green)),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey300, thickness: 0.5),
            pw.Text(labels.footer,
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          ],
        ),
      ),
    );
    return doc.save();
  }
}
