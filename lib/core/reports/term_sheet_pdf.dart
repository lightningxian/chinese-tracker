import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/term_sheet.dart';
import 'report_pdf_fonts.dart';

/// The words of the printed sheet, in the reader's language.
class TermSheetPdfLabels {
  const TermSheetPdfLabels({
    required this.title,
    required this.groupTitle,
    required this.no,
    required this.pinyinName,
    required this.chineseName,
    required this.latinName,
    required this.price,
    required this.left,
    required this.printed,
  });

  final String title;
  final String Function(int size) groupTitle;
  final String no;
  final String pinyinName;
  final String chineseName;
  final String latinName;
  final String price;
  final String left;
  final String printed;
}

/// Owner 2026-12-16: the Term sheet as the paper "DAFTAR TERM MURID":
/// A4 landscape, one table per voucher size, red rows = nothing left,
/// orange = one left. Built on the device; nothing is sent.
abstract final class TermSheetPdf {
  static const red = PdfColor.fromInt(0xFFF6A3A3);
  static const orange = PdfColor.fromInt(0xFFF8D2B4);
  static const grey = PdfColor.fromInt(0xFFEDEDED);

  static Future<Uint8List> build(
    List<TermSheetGroup> groups,
    TermSheetPdfLabels labels, {
    required String printedOn,
  }) async {
    final theme = await ReportPdfFonts.loadTheme();
    final doc = pw.Document(theme: theme);
    for (final g in groups) {
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(22),
        header: (_) => pw.Column(children: [
          pw.Center(
              child: pw.Text(labels.title,
                  style: const pw.TextStyle(
                      fontSize: 13, fontWeight: pw.FontWeight.bold))),
          pw.Center(
              child: pw.Text(labels.groupTitle(g.packageSize),
                  style: const pw.TextStyle(
                      fontSize: 12, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(height: 8),
        ]),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('${labels.printed} $printedOn',
                style:
                    const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
            pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
                style:
                    const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
          ],
        ),
        build: (_) => [_table(g, labels)],
      ));
    }
    if (groups.isEmpty) {
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (_) => pw.Center(child: pw.Text(labels.title)),
      ));
    }
    return doc.save();
  }

  static pw.Widget _table(TermSheetGroup g, TermSheetPdfLabels labels) {
    final size = g.packageSize;
    // Wider boxes for an 8-session sheet, like the paper.
    final box = size <= 8 ? 46.0 : 28.0;
    final widths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(22),
      1: const pw.FixedColumnWidth(88),
      2: const pw.FixedColumnWidth(58),
      3: const pw.FlexColumnWidth(),
      4: const pw.FixedColumnWidth(36),
      for (var i = 0; i < size; i++) 5 + i: pw.FixedColumnWidth(box),
      5 + size: const pw.FixedColumnWidth(28),
    };
    pw.Widget cell(String text,
            {bool bold = false,
            double font = 8,
            PdfColor? bg,
            pw.Alignment? align,
            PdfColor? color}) =>
        pw.Container(
          color: bg,
          alignment: align ?? pw.Alignment.center,
          padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: pw.Text(text,
              maxLines: 1,
              style: pw.TextStyle(
                  fontSize: font,
                  color: color,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        );
    final header = pw.TableRow(
      repeat: true,
      children: [
        cell(labels.no, bold: true),
        cell(labels.pinyinName, bold: true),
        cell(labels.chineseName, bold: true),
        cell(labels.latinName, bold: true),
        cell(labels.price, bold: true),
        for (var i = 1; i <= size; i++) cell('$i', bold: true),
        cell(labels.left, bold: true),
      ],
    );
    var n = 0;
    final rows = [
      for (final r in g.rows)
        () {
          n++;
          final bg = r.finished ? red : (r.lastOne ? orange : null);
          return pw.TableRow(
            decoration: bg == null ? null : pw.BoxDecoration(color: bg),
            children: [
              cell('$n'),
              cell(r.pinyinName, align: pw.Alignment.centerLeft, font: 8.5),
              cell(r.chineseName, font: 10),
              cell(r.latinName, align: pw.Alignment.centerLeft, font: 9),
              cell(r.term.priceNote),
              for (var i = 0; i < r.cells.length; i++)
                cell(
                  r.cells[i].label,
                  font: 7,
                  color: r.cells[i].kind == TermCellKind.booked
                      ? PdfColors.grey600
                      : null,
                  // The last two boxes are greyed on the paper sheet.
                  bg: bg == null &&
                          r.cells[i].kind == TermCellKind.empty &&
                          i >= size - 2
                      ? grey
                      : null,
                ),
              cell('${r.left}', bold: true, font: 9),
            ],
          );
        }(),
    ];
    return pw.Table(
      border: pw.TableBorder.all(width: 0.6, color: PdfColors.grey800),
      columnWidths: widths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [header, ...rows],
    );
  }
}
