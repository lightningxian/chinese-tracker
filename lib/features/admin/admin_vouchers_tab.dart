import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/paging/date_range.dart';
import '../../core/paging/paged_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/class_term_widgets.dart' show showVoucherDeleteDialog;
import '../../core/widgets/app_card.dart';
import '../../core/utils/csv_export.dart';
import '../../core/widgets/paging_bars.dart';
import '../../core/widgets/app_data_table.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/voucher_validity.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../models/invoice.dart';
import '../../models/student_class_term.dart';
import '../../services/firestore_service.dart';
import '../../services/promotion_service.dart';
import '../../core/utils/load_errors.dart';

class AdminVouchersTab extends StatefulWidget {
  const AdminVouchersTab({super.key});

  @override
  State<AdminVouchersTab> createState() => _AdminVouchersTabState();
}

/// Payment state of a voucher, from its linked invoice.
enum _PaymentState { paid, pending, none }

class _AdminVouchersTabState extends State<AdminVouchersTab> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _sortColumnId;
  bool _sortAscending = true;

  /// null = all; otherwise only vouchers in that payment state (applied to
  /// the page: the state comes from the voucher's invoice).
  _PaymentState? _paymentFilter;
  Map<String, Invoice> _invoicesById = const {};

  // Build 9 Then list: 25 vouchers a page (all dates by default, so an
  // active voucher bought months ago is not hidden); a search is a small
  // bounded query; names and invoices are read for the page only.
  late final FirestoreService _firestore = context.read<FirestoreService>();
  late final PagedController<StudentClassTerm> _pages = PagedController<StudentClassTerm>(
    build: (range) => _searchResults != null
        ? ListPageSource(_searchResults!)
        : _firestore.voucherSource(range),
    range: const DateRangeSel.all(),
  )..addListener(_onPage);
  List<StudentClassTerm>? _searchResults;
  Timer? _debounce;
  Map<String, String> _labels = const {};

  Future<void> _onPage() async {
    final items = _pages.items;
    final ids = items.map((t) => t.studentId).where((id) => !_labels.containsKey(id)).toSet();
    final invoiceIds = items
        .map((t) => t.sourceInvoiceId ?? '')
        .where((id) => id.isNotEmpty && !_invoicesById.containsKey(id))
        .toSet();
    try {
      final labels = ids.isEmpty ? const <String, String>{} : await PromotionService().staffLabels(ids);
      final invoices = invoiceIds.isEmpty
          ? const <String, Invoice>{}
          : await _firestore.invoicesByIds(invoiceIds);
      if (!mounted) return;
      setState(() {
        _labels = {..._labels, for (final id in ids) id: labels[id] ?? ''};
        _invoicesById = {..._invoicesById, ...invoices};
      });
    } catch (e) {
      debugPrint('voucher page: $e');
    }
  }

  /// The student's name. An account that was deleted has no profile any more:
  /// then the name kept on the payment (owner 2026-12-14: the page showed
  /// the account's internal code).
  Map<String, String> _names(AppLocalizations l, List<StudentClassTerm> terms,
          Map<String, String> labels) =>
      {
        for (final t in terms)
          t.studentId: switch (labels[t.studentId]) {
            null => '…',
            '' => l.adminVouchersDeletedAccount(
                (_invoicesById[t.sourceInvoiceId]?.studentName ?? '').trim().isEmpty
                    ? l.adminVouchersUnknownStudent
                    : _invoicesById[t.sourceInvoiceId]!.studentName!.trim()),
            final name => name,
          },
      };

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final q = text.trim();
      _searchResults = q.isEmpty ? null : await _firestore.searchVouchers(q);
      if (mounted) _pages.reload();
    });
  }

  _PaymentState _paymentState(StudentClassTerm term) {
    final inv = _invoicesById[term.sourceInvoiceId];
    if (inv == null) return _PaymentState.none;
    return inv.isPaid ? _PaymentState.paid : _PaymentState.pending;
  }

  /// Owner 2026-12-11: the payment as a short word plus a small caption
  /// (date and where it came from), so the pill never wraps.
  (String label, String caption, Color color) _payment(
    AppLocalizations l,
    StudentClassTerm term,
  ) {
    final inv = _invoicesById[term.sourceInvoiceId];
    final source = switch (term.source.isNotEmpty ? term.source : (inv?.paymentMethod ?? '')) {
      'app' => l.invoicesBoughtInApp,
      'cash' => l.voucherSourceCash,
      'transfer' => l.voucherSourceTransfer,
      'midtrans' => l.voucherSourceOnline,
      _ => '',
    };
    return switch (_paymentState(term)) {
      _PaymentState.paid => (
          l.adminInvoicesStatusPaid,
          [
            if (inv?.paidAt != null) DateFormat('d MMM y').format(inv!.paidAt!),
            if (source.isNotEmpty) source,
          ].join(' · '),
          AppColors.success,
        ),
      _PaymentState.pending => (l.adminVouchersPendingPayment, '', AppColors.chipAmberFg),
      _PaymentState.none when term.isFromBeforeApp => (
          l.adminVouchersBeforeApp,
          '',
          AppColors.textSecondary,
        ),
      _PaymentState.none => (l.adminVouchersNoPayment, '', AppColors.error),
    };
  }

  (String label, Color color) _paymentLabel(
    AppLocalizations l,
    StudentClassTerm term,
  ) {
    final inv = _invoicesById[term.sourceInvoiceId];
    // Build 5: where the voucher came from.
    final source = switch (term.source.isNotEmpty ? term.source : (inv?.paymentMethod ?? '')) {
      'app' => l.invoicesBoughtInApp,
      'cash' => l.voucherSourceCash,
      'transfer' => l.voucherSourceTransfer,
      'midtrans' => l.voucherSourceOnline,
      _ => '',
    };
    return switch (_paymentState(term)) {
      _PaymentState.paid => (
          '${l.adminInvoicesStatusPaid}${inv?.paidAt != null ? ' · ${DateFormat('d MMM').format(inv!.paidAt!)}' : ''}'
          '${source.isEmpty ? '' : ' · $source'}',
          AppColors.success,
        ),
      _PaymentState.pending => (
          l.adminVouchersPendingPayment,
          AppColors.brandYellow,
        ),
      _PaymentState.none when term.isFromBeforeApp => (
          l.adminVouchersBeforeApp,
          AppColors.textSecondary,
        ),
      _PaymentState.none => (l.adminVouchersNoPayment, AppColors.error),
    };
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _onSort(String columnId) {
    setState(() {
      if (_sortColumnId == columnId) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumnId = columnId;
        _sortAscending = true;
      }
    });
  }

  List<StudentClassTerm> _sorted(
    List<StudentClassTerm> terms,
    Map<String, String> usersById,
  ) {
    final columnId = _sortColumnId;
    if (columnId == null) return terms;

    final sorted = [...terms];
    sorted.sort((a, b) {
      final compare = switch (columnId) {
        'code' => (a.voucherCode ?? '').compareTo(b.voucherCode ?? ''),
        'student' => (usersById[a.studentId] ?? '')
            .toLowerCase()
            .compareTo((usersById[b.studentId] ?? '').toLowerCase()),
        'package' => a.packageSize.compareTo(b.packageSize),
        'remaining' => a.sessionsRemaining.compareTo(b.sessionsRemaining),
        'deadline' => a.deadlineSortKey.compareTo(b.deadlineSortKey),
        'status' => a.voucherStatusLabel.compareTo(b.voucherStatusLabel),
        'payment' => _paymentState(a).index.compareTo(_paymentState(b).index),
        _ => 0,
      };
      return _sortAscending ? compare : -compare;
    });
    return sorted;
  }

  Color _statusColor(String status) {
    return switch (status) {
      'depleted' => AppColors.textSecondary,
      'low' => AppColors.chipAmberFg,
      'expired' => AppColors.error,
      _ => AppColors.success,
    };
  }

  void _open(StudentClassTerm term) => context.push('/admin/vouchers/${term.id}');

  /// "12 days left", "Ends today" or "Ended", from the deadline.
  (String, Color) _deadlineCaption(AppLocalizations l, StudentClassTerm term) {
    final days = term.daysLeft();
    if (term.isExpired || (days != null && days < 0)) return (l.voucherHasEnded, AppColors.error);
    if (days == null) return ('', AppColors.textSecondary);
    if (days == 0) return (l.voucherEndsToday, AppColors.chipAmberFg);
    return (l.voucherDaysLeft(days), days <= 7 ? AppColors.chipAmberFg : AppColors.textSecondary);
  }

  String _displayDate(String dateKey) {
    final parsed = DateTime.tryParse(dateKey);
    if (parsed == null) return dateKey.isEmpty ? '—' : dateKey;
    return DateFormat('d MMM yyyy').format(parsed);
  }

  List<StudentClassTerm> _filter(
    List<StudentClassTerm> terms,
    Map<String, String> usersById,
  ) {
    return terms.where((term) {
      return _paymentFilter == null || _paymentState(term) == _paymentFilter;
    }).toList();
  }

  static const _horizontalPadding = 20.0;

  List<String> _csvHeader(AppLocalizations l) => [
        l.adminVouchersColVoucher,
        l.commonStudent,
        l.adminVouchersColSessions,
        l.adminVouchersColUsed,
        l.adminVouchersColRemaining,
        l.adminVouchersColStart,
        l.adminVouchersColDeadline,
        l.profileWidgetStatus,
        l.adminVouchersColPayment,
      ];

  List<Object?> _csvRow(
    AppLocalizations l,
    StudentClassTerm t,
    Map<String, String> usersById,
  ) {
    final invoice = _invoicesById[t.sourceInvoiceId];
    return [
      t.voucherCode ?? '',
      usersById[t.studentId] ?? t.studentId,
      t.packageSize,
      t.sessionsUsed,
      t.sessionsRemaining,
      t.startDate,
      t.deadlineDate,
      t.voucherStatusLocalized(l),
      t.isFromBeforeApp
          ? l.adminVouchersBeforeApp
          : !t.hasPayment
          ? l.adminVouchersNoPayment
          : invoice == null
              ? l.adminVouchersInvoiceMissing
              : invoice.status.localized(l),
    ];
  }

  Widget _buildVoucherTable({
    required BuildContext context,
    required List<StudentClassTerm> terms,
    required Map<String, String> usersById,
  }) {
    final l = context.l10n;
    return AppDataTable<StudentClassTerm>(
      rows: _sorted(terms, usersById),
      columns: _buildColumns(context, usersById),
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _onSort,
      onRowTap: _open,
      mobileCardBuilder: (term) => _VoucherCard(
        onOpen: () => _open(term),
        term: term,
        studentName: usersById[term.studentId] ?? l.adminVouchersUnknownStudent,
        payment: _paymentLabel(l, term),
        statusColor: _statusColor(term.voucherStatusLabel),
        displayDate: _displayDate,
        onEdit: () => context.push('/admin/vouchers/${term.id}/edit'),
        onDelete: () => _confirmDelete(
          context,
          term,
          usersById[term.studentId] ?? l.adminVouchersUnknownStudent,
        ),
      ),
    );
  }

  List<AppTableColumn<StudentClassTerm>> _buildColumns(
    BuildContext context,
    Map<String, String> usersById,
  ) {
    final l = context.l10n;
    final cellStyle = TextStyle(fontSize: 13, color: AppColors.textPrimary);
    final metaStyle = TextStyle(fontSize: 12, color: AppColors.textSecondary);

    return [
      AppTableColumn<StudentClassTerm>(
        id: 'code',
        label: l.adminVouchersVoucherCode,
        sortable: true,
        flex: 2,
        cell: (term) => Text(
          term.voucherCode ?? '—',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
            letterSpacing: 0.4,
          ),
        ),
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'student',
        label: l.commonStudent,
        sortable: true,
        flex: 2,
        cell: (term) {
          // Staff label `中文名 (Latin name)`: the Chinese name on top.
          final label = usersById[term.studentId] ?? l.adminVouchersUnknownStudent;
          final cut = label.indexOf(' (');
          final top = cut > 0 ? label.substring(0, cut) : label;
          final below = cut > 0 && label.endsWith(')')
              ? label.substring(cut + 2, label.length - 1)
              : '';
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(top,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cellStyle.copyWith(fontWeight: FontWeight.w600)),
              if (below.isNotEmpty)
                Text(below, maxLines: 1, overflow: TextOverflow.ellipsis, style: metaStyle),
            ],
          );
        },
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'package',
        label: l.adminVouchersColPackage,
        sortable: true,
        width: 110,
        cell: (term) => Text(
          term.nameChinese.isNotEmpty
              ? term.nameChinese
              : l.termSessionsCount(term.packageSize),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: metaStyle,
        ),
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'remaining',
        label: l.studentHomeSessionsLeft,
        sortable: true,
        width: 120,
        cell: (term) {
          final total = term.packageSize <= 0 ? 1 : term.packageSize;
          final share = (term.sessionsRemaining / total).clamp(0.0, 1.0);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '${term.sessionsRemaining}',
                      style: cellStyle.copyWith(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' / ${term.packageSize}', style: metaStyle),
                ]),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 5,
                  backgroundColor: AppColors.border,
                  color: _statusColor(term.voucherStatusLabel),
                ),
              ),
            ],
          );
        },
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'deadline',
        label: l.adminVouchersColDeadline,
        sortable: true,
        width: 130,
        cell: (term) {
          if (term.waitsForFirstClass) {
            return Text(voucherUntilText(l, term),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: metaStyle);
          }
          final (caption, color) = _deadlineCaption(l, term);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_displayDate(term.deadlineDate),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: cellStyle),
              if (caption.isNotEmpty)
                Text(caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: metaStyle.copyWith(color: color)),
            ],
          );
        },
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'status',
        label: l.profileWidgetStatus,
        sortable: true,
        width: 120,
        cell: (term) => StatusPill(
          label: term.voucherStatusLocalized(l),
          color: _statusColor(term.voucherStatusLabel),
        ),
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'payment',
        label: l.adminVouchersColPayment,
        sortable: true,
        width: 150,
        cell: (term) {
          final (label, caption, color) = _payment(l, term);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusPill(label: label, color: color),
              if (caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(caption,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: metaStyle),
                ),
            ],
          );
        },
      ),
      AppTableColumn<StudentClassTerm>(
        id: 'actions',
        label: l.adminUsersColActions,
        width: 140,
        alignment: Alignment.centerRight,
        cell: (term) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _VoucherIconAction(
              icon: Icons.history,
              tooltip: l.voucherOpen,
              onPressed: () => _open(term),
            ),
            const SizedBox(width: 8),
            _VoucherIconAction(
              icon: Icons.edit_outlined,
              tooltip: l.adminVouchersEdit,
              onPressed: () => context.push('/admin/vouchers/${term.id}/edit'),
            ),
            const SizedBox(width: 10),
            _VoucherIconAction(
              icon: Icons.delete_outline,
              tooltip: l.adminVouchersDelete,
              color: AppColors.error,
              onPressed: () => _confirmDelete(
                context,
                term,
                usersById[term.studentId] ?? l.adminVouchersUnknownStudent,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _confirmDelete(
    BuildContext context,
    StudentClassTerm term,
    String studentName,
  ) async {
    final l = context.l10n;
    final code = term.voucherCode ?? l.adminVouchersThisVoucher;
    final reason = await showVoucherDeleteDialog(
      context,
      title: l.adminVouchersDeleteTitle,
      body: l.adminVouchersDeleteBody(code, studentName),
    );
    if (reason == null || !context.mounted) return;

    try {
      await context.read<FirestoreService>().deleteClassTerm(term.id, reason: reason);
      _pages.refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.adminVouchersDeleted(code))),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyError(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _pages,
      builder: (context, _) => _buildPage(context),
    );
  }

  /// The CSV follows the search or the date range, not the visible page.
  Future<void> _exportCsv() async {
    final l = context.l10n;
    final rows = await fetchRowsForExport(context, _pages);
    if (rows == null || !mounted) return;
    final ids = rows.map((t) => t.studentId).toSet();
    final labels = await PromotionService().staffLabels(ids);
    final invoices = await _firestore.invoicesByIds(rows.map((t) => t.sourceInvoiceId ?? ''));
    _invoicesById = {..._invoicesById, ...invoices};
    final names = _names(l, rows, {for (final id in ids) id: labels[id] ?? ''});
    await CsvExport.download(
      fileStem: 'vouchers',
      header: _csvHeader(l),
      rows: [for (final t in rows) _csvRow(l, t, names)],
    );
  }

  Widget _buildPage(BuildContext context) {
    {
      {
        final l = context.l10n;
        // Staff label `中文名 (Latin name)` (PLAN.md §3), for the page.
        final usersById = _names(l, _pages.items, _labels);
        final terms = _filter(_pages.items, usersById);

        return PagedListBody<StudentClassTerm>(
          controller: _pages,
          padding: const EdgeInsets.all(_horizontalPadding),
          itemBuilder: (context, _) => const SizedBox.shrink(),
          emptyIcon: Icons.confirmation_number_outlined,
          emptyTitle: _query.trim().isEmpty ? l.adminVouchersEmptyTitle : l.adminVouchersNoMatch,
          emptySubtitle: l.adminVouchersEmptySubtitle,
          body: _buildVoucherTable(context: context, terms: terms, usersById: usersById),
          header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.chipBlueBg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.chipBlueFg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l.adminVouchersIntro,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _query = value);
                _search(value);
              },
              decoration: InputDecoration(
                hintText: l.adminVouchersSearchHint,
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (label, value) in <(String, _PaymentState?)>[
                  (l.adminVouchersFilterAll, null),
                  (l.adminVouchersPendingPayment, _PaymentState.pending),
                  (l.adminVouchersNoPayment, _PaymentState.none),
                  (l.adminInvoicesStatusPaid, _PaymentState.paid),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _paymentFilter == value,
                    onSelected: (_) => setState(() => _paymentFilter = value),
                    selectedColor: AppColors.teal.withValues(alpha: 0.15),
                    checkmarkColor: AppColors.teal,
                  ),
                OutlinedButton.icon(
                  onPressed: _exportCsv,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(l.pagingExportCsv),
                ),
                // Owner 2026-12-16: the paper term list, filled by the app.
                FilledButton.icon(
                  onPressed: () => context.push('/admin/vouchers/sheet'),
                  icon: const Icon(Icons.grid_on_outlined, size: 18),
                  label: Text(l.termSheetTitle),
                ),
              ],
            ),
            if (_searchResults == null) ...[
              const SizedBox(height: 10),
              DateRangeBar(value: _pages.range, onChanged: _pages.setRange),
            ],
          ],
          ),
        );
      }
    }
  }

}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({
    required this.onOpen,
    required this.term,
    required this.studentName,
    required this.payment,
    required this.statusColor,
    required this.displayDate,
    required this.onEdit,
    required this.onDelete,
  });

  final StudentClassTerm term;
  final String studentName;
  final (String, Color) payment;
  final Color statusColor;
  final String Function(String) displayDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final code = term.voucherCode ?? '—';

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      code,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                        letterSpacing: 0.4,
                      ),
                    ),
                    if (term.nameChinese.isNotEmpty)
                      Text(term.nameChinese,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      studentName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.adminVouchersCardSessions(
                        term.packageSize,
                        term.sessionsRemaining,
                      ),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      term.waitsForFirstClass
                          ? voucherUntilText(context.l10n, term)
                          : '${displayDate(term.startDate)} → '
                              '${displayDate(term.deadlineDate)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (term.notes != null && term.notes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        term.notes!,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusPill(
                    label: term.voucherStatusLocalized(l),
                    color: statusColor,
                  ),
                  const SizedBox(height: 6),
                  StatusPill(label: payment.$1, color: payment.$2),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _VoucherIconAction(
                icon: Icons.edit_outlined,
                tooltip: l.adminVouchersEdit,
                onPressed: onEdit,
              ),
              const SizedBox(width: 10),
              _VoucherIconAction(
                icon: Icons.delete_outline,
                tooltip: l.adminVouchersDelete,
                color: AppColors.error,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoucherIconAction extends StatelessWidget {
  _VoucherIconAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    Color? color,
  }) : color = color ?? AppColors.navy;

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.07),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color.withValues(alpha: 0.14)),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 17, color: color),
          ),
        ),
      ),
    );
  }
}
