import 'dart:io';

import 'package:chinese_tracker/core/reports/payment_receipt_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Owner 2026-12-01: the payment receipt PDF builds with Chinese text.
/// Set RECEIPT_OUT=<file.pdf> to keep a copy to look at.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds a one-page receipt', () async {
    await initializeDateFormatting('id');
    final bytes = await PaymentReceiptPdf.build(
      ReceiptData(
        invoiceNumber: 'ES-INV-0001',
        paidAt: DateTime(2026, 12, 1, 10, 30),
        studentName: '陈美琳 (Angeline Santoso)',
        item: '16 sesi · 十六节课',
        sessions: 16,
        method: 'Transfer',
        amount: 3950000,
      ),
      const ReceiptLabels(
        title: 'Kuitansi pembayaran',
        number: 'No.',
        datePaid: 'Tanggal bayar',
        student: 'Murid',
        item: 'Untuk',
        sessions: 'Sesi kelas',
        method: 'Cara bayar',
        amount: 'Jumlah dibayar',
        status: 'Status',
        paid: 'Lunas',
        footer: 'Kuitansi ini dibuat oleh aplikasi Easy Study.',
      ),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
    final out = Platform.environment['RECEIPT_OUT'];
    if (out != null && out.isNotEmpty) File(out).writeAsBytesSync(bytes);
  });
}
