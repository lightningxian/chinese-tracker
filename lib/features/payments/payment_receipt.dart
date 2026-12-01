import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/reports/payment_receipt_pdf.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../models/invoice.dart';

/// Owner 2026-12-01: makes the payment receipt of a paid invoice and saves
/// it (a download on the web, the share sheet on a phone).
Future<void> downloadPaymentReceipt(BuildContext context, Invoice invoice) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final indonesian = Localizations.localeOf(context).languageCode == 'id';
  final item = [
    invoice.itemLocalized(l),
    if (invoice.nameChinese.isNotEmpty) invoice.nameChinese,
  ].join(' · ');
  try {
    final bytes = await PaymentReceiptPdf.build(
      ReceiptData(
        invoiceNumber: invoice.invoiceNumber,
        paidAt: invoice.paidAt,
        studentName: (invoice.studentName ?? '').isEmpty ? '—' : invoice.studentName!,
        item: item,
        sessions: invoice.sessions > 0 ? invoice.sessions : invoice.packageSize,
        method: invoice.methodLocalized(l),
        amount: invoice.amount,
      ),
      ReceiptLabels(
        title: l.receiptTitle,
        number: l.receiptNumber,
        datePaid: l.receiptDatePaid,
        student: l.receiptStudent,
        item: l.receiptItem,
        sessions: l.receiptSessions,
        method: l.receiptMethod,
        amount: l.receiptAmount,
        status: l.receiptStatus,
        paid: l.receiptPaid,
        footer: l.receiptFooter,
      ),
      locale: indonesian ? 'id_ID' : 'en_US',
    );
    final safe = invoice.invoiceNumber.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    await Printing.sharePdf(bytes: bytes, filename: 'receipt_$safe.pdf');
  } catch (_) {
    messenger.showSnackBar(SnackBar(
      content: Text(l.receiptFailed),
      backgroundColor: AppColors.error,
    ));
  }
}
