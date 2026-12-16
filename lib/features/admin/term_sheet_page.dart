import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../core/reports/term_sheet_pdf.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/csv_export.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../models/student_class_term.dart';
import '../../models/term_sheet.dart';
import 'term_sheet_view_model.dart';

/// Owner 2026-12-16: "a report like this, basically showing how many left on
/// the term": the paper DAFTAR TERM MURID, one row per voucher (a student
/// with two vouchers has two rows), one table per size, red = nothing left,
/// orange = one left. HARGA is typed by the admin; PDF and Excel downloads.
class TermSheetPage extends StatefulWidget {
  const TermSheetPage({super.key, this.embedded = false, this.source});

  final bool embedded;

  /// For tests; the app reads Firestore.
  final TermSheetSource? source;

  @override
  State<TermSheetPage> createState() => _TermSheetPageState();
}

class _TermSheetPageState extends State<TermSheetPage> {
  late final TermSheetViewModel _vm =
      TermSheetViewModel(widget.source ?? FirestoreTermSheetSource())..load();

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _editPrice(StudentClassTerm term) async {
    final l = context.l10n;
    final controller = TextEditingController(text: term.priceNote);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.termSheetPriceTitle(term.voucherCode ?? '')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
          decoration: InputDecoration(
            labelText: l.termSheetPrice,
            helperText: l.termSheetPriceHelp,
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).maybePop(),
              child: Text(l.commonCancel)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text),
              child: Text(l.commonSave)),
        ],
      ),
    );
    controller.dispose();
    if (value == null || value.trim() == term.priceNote || !mounted) return;
    try {
      await _vm.setPriceNote(term, value);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(friendlyError(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _downloadPdf() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await TermSheetPdf.build(
        _vm.groups,
        TermSheetPdfLabels(
          title: l.termSheetPrintTitle,
          groupTitle: l.termSheetGroupTitle,
          no: l.termSheetNo,
          pinyinName: l.termSheetPinyinName,
          chineseName: l.termSheetChineseName,
          latinName: l.termSheetLatinName,
          price: l.termSheetPrice,
          left: l.termSheetLeft,
          printed: l.termSheetPrinted,
        ),
        printedOn: AppDates.day(DateTime.now()),
      );
      await Printing.sharePdf(
          bytes: bytes, filename: 'term_sheet_${_vm.todayKey}.pdf');
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
            content: Text(friendlyError(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _downloadExcel() async {
    final l = context.l10n;
    final rows = TermSheet.csvRows(
      _vm.groups,
      title: l.termSheetGroupTitle,
      header: [
        l.termSheetNo,
        l.termSheetPinyinName,
        l.termSheetChineseName,
        l.termSheetLatinName,
        l.termSheetVoucher,
        l.termSheetPrice,
      ],
    );
    // CsvExport writes header + rows; the sheet carries its own headers.
    await CsvExport.download(
      fileStem: 'term_sheet',
      header: [l.termSheetPrintTitle],
      rows: rows,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final ready = !_vm.loading && _vm.error == null;
        return ShellNestedPage(
          embedded: widget.embedded,
          title: l.termSheetTitle,
          actions: [
            OutlinedButton.icon(
              onPressed: ready ? _downloadPdf : null,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: Text(l.termSheetPdf),
            ),
            OutlinedButton.icon(
              onPressed: ready ? _downloadExcel : null,
              icon: const Icon(Icons.table_view_outlined, size: 18),
              label: Text(l.termSheetExcel),
            ),
          ],
          child: _body(context),
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    final l = context.l10n;
    if (_vm.error != null) {
      return Center(
        child: Text(friendlyError(_vm.error),
            style: TextStyle(color: AppColors.error)),
      );
    }
    if (_vm.loading && _vm.groups.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: Text(
                  l.termSheetWithFinished(TermSheetViewModel.finishedDays)),
              selected: _vm.withFinished,
              onSelected: _vm.setWithFinished,
            ),
            _Legend(
                color: _rowColor(finished: true),
                text: l.termSheetLegendFinished),
            _Legend(
                color: _rowColor(lastOne: true),
                text: l.termSheetLegendLastOne),
            Text('✓ = ${l.termSheetLegendPaper}',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text('(12/9) = ${l.termSheetLegendBooked}',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 16),
        if (_vm.groups.isEmpty)
          Text(l.termSheetEmpty,
              style: TextStyle(color: AppColors.textSecondary)),
        for (final g in _vm.groups) ...[
          Text('${l.termSheetGroupTitle(g.packageSize)} (${g.rows.length})',
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          _SheetTable(
            group: g,
            onPrice: _editPrice,
            onOpen: (t) => context.push('/admin/vouchers/${t.id}'),
          ),
          const SizedBox(height: 26),
        ],
      ],
    );
  }
}

Color? _rowColor({bool finished = false, bool lastOne = false}) {
  // As strong as the paper sheet: red = nothing left, orange = one left.
  if (finished) return AppColors.error.withValues(alpha: 0.38);
  if (lastOne) return AppColors.chipAmberFg.withValues(alpha: 0.32);
  return null;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});

  final Color? color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      );
}

/// The paper grid. Wide on purpose (it is a sheet of boxes): on a narrow
/// screen it scrolls sideways; the PDF is the version for printing.
class _SheetTable extends StatelessWidget {
  const _SheetTable(
      {required this.group, required this.onPrice, required this.onOpen});

  final TermSheetGroup group;
  final void Function(StudentClassTerm term) onPrice;
  final void Function(StudentClassTerm term) onOpen;

  static const _no = 40.0;
  static const _name = 200.0;
  static const _price = 62.0;
  static const _left = 50.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = group.packageSize;
    final box = size <= 8 ? 56.0 : 40.0;
    final line = BorderSide(color: AppColors.border);

    Widget cell(double width, Widget child,
            {Color? bg, Alignment align = Alignment.center}) =>
        Container(
          width: width,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: align,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          decoration: BoxDecoration(color: bg, border: Border(right: line)),
          child: child,
        );
    final head = TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
        color: AppColors.textSecondary);

    final rows = <Widget>[
      Container(
        decoration: BoxDecoration(
            color: AppColors.surface, border: Border(bottom: line)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(_no, Text(l.termSheetNo, style: head)),
              cell(_name, Text(l.termSheetStudent, style: head),
                  align: Alignment.centerLeft),
              cell(_price, Text(l.termSheetPrice, style: head)),
              for (var i = 1; i <= size; i++)
                cell(box, Text('$i', style: head)),
              cell(_left, Text(l.termSheetLeft, style: head)),
            ],
          ),
        ),
      ),
    ];
    var n = 0;
    for (final r in group.rows) {
      n++;
      final bg = _rowColor(finished: r.finished, lastOne: r.lastOne);
      rows.add(Container(
        decoration: BoxDecoration(color: bg, border: Border(bottom: line)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cell(_no, Text('$n')),
              cell(
                _name,
                InkWell(
                  onTap: () => onOpen(r.term),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (r.chineseName.isNotEmpty)
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: r.chineseName,
                              style: const TextStyle(fontSize: 15)),
                          if (r.pinyinName.isNotEmpty)
                            TextSpan(
                                text: '  ${r.pinyinName}',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                        ])),
                      Text(r.latinName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: r.chineseName.isEmpty ? 14 : 12,
                              color: r.chineseName.isEmpty
                                  ? null
                                  : AppColors.textSecondary)),
                      Text(r.term.voucherCode ?? '',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.teal)),
                    ],
                  ),
                ),
                align: Alignment.centerLeft,
              ),
              cell(
                _price,
                Tooltip(
                  message: l.termSheetPriceTooltip,
                  child: InkWell(
                    onTap: () => onPrice(r.term),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: double.infinity,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: r.term.priceNote.isEmpty
                          ? Icon(Icons.edit_outlined,
                              size: 15, color: AppColors.textSecondary)
                          : Text(r.term.priceNote,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < r.cells.length; i++)
                cell(
                  box,
                  Text(
                    r.cells[i].kind == TermCellKind.booked
                        ? '(${r.cells[i].label})'
                        : r.cells[i].label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: r.cells[i].kind == TermCellKind.booked
                          ? AppColors.textSecondary
                          : null,
                    ),
                  ),
                  // The last two boxes are greyed on the paper sheet.
                  bg: bg == null &&
                          r.cells[i].kind == TermCellKind.empty &&
                          i >= size - 2
                      ? AppColors.tableLine.withValues(alpha: 0.6)
                      : null,
                ),
              cell(
                  _left,
                  Text('${r.left}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15))),
            ],
          ),
        ),
      ));
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, children: rows),
        ),
      ),
    );
  }
}
