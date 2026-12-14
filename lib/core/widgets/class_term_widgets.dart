import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../theme/app_theme.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../models/attendance_record.dart';
import '../../models/invoice.dart';
import '../../models/student_class_term.dart';
import '../../models/voucher_timeline.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../utils/money_format.dart';
import 'app_card.dart';
import 'status_pill.dart';
import 'voucher_validity.dart';
import '../utils/load_errors.dart';

String _formatDateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

String _displayDate(String dateKey) {
  final parsed = DateTime.tryParse(dateKey);
  if (parsed == null) return dateKey.isEmpty ? '—' : dateKey;
  return DateFormat('d MMM yyyy').format(parsed);
}

/// The voucher's dates; `deadline` null = it starts at the first class.
Future<({DateTime start, DateTime? deadline})?> _pickTermDates(
  BuildContext context, {
  required DateTime initialStart,
  required int validDays,
}) async {
  final l = context.l10n;
  var start = initialStart;
  var deadline = initialStart.add(Duration(days: validDays));
  var firstClass = true;

  return showDialog<({DateTime start, DateTime? deadline})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> pickStart() async {
          final picked = await showDatePicker(
            context: context,
            initialDate: start,
            firstDate: DateTime(2020),
            lastDate: DateTime(2035),
          );
          if (picked != null) {
            setState(() {
              start = picked;
              if (deadline.isBefore(start)) deadline = start;
            });
          }
        }

        Future<void> pickDeadline() async {
          final picked = await showDatePicker(
            context: context,
            initialDate: deadline.isBefore(start) ? start : deadline,
            firstDate: start,
            lastDate: DateTime(2035),
          );
          if (picked != null) setState(() => deadline = picked);
        }

        return AlertDialog(
          title: Text(l.termDatesTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FirstClassSwitch(
                value: firstClass,
                days: validDays,
                onChanged: (v) => setState(() => firstClass = v),
              ),
              if (!firstClass) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.termStartDate),
                  subtitle: Text(_formatDateKey(start)),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: pickStart,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.termDeadlineDate),
                  subtitle: Text(_formatDateKey(deadline)),
                  trailing: const Icon(Icons.event_outlined),
                  onTap: pickDeadline,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, (start: start, deadline: firstClass ? null : deadline)),
              child: Text(l.termSave),
            ),
          ],
        );
      },
    ),
  );
}

class ClassTermBalanceCard extends StatelessWidget {
  const ClassTermBalanceCard({
    super.key,
    required this.terms,
    this.compact = false,
    this.emphasized = false,
  });

  final List<StudentClassTerm> terms;
  final bool compact;
  final bool emphasized;

  StudentClassTerm? _primaryActiveTerm(List<StudentClassTerm> active) {
    if (active.isEmpty) return null;
    final sorted = List<StudentClassTerm>.from(active)
      ..sort((a, b) => a.deadlineSortKey.compareTo(b.deadlineSortKey));
    return sorted.first;
  }

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();
    final l = context.l10n;
    final remaining = firestore.totalRemainingClassSessions(terms);
    final activeTerms =
        terms.where((t) => t.isActive && t.isWithinTermDates).toList();
    final activePackages = activeTerms.length;
    final primary = _primaryActiveTerm(activeTerms);

    if (emphasized) {
      final isEmpty = remaining <= 0;
      final isLow = remaining > 0 && remaining <= 2;
      final accent = isEmpty
          ? AppColors.error
          : isLow
              ? AppColors.brandYellow
              : AppColors.teal;

      return AppCard(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '$remaining',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: isEmpty ? AppColors.error : AppColors.navy,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.termMeetingsLeftTitle(remaining),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: AppColors.navy,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (isEmpty)
                      Text(
                        l.termNoPaidSessions,
                        style: TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      )
                    else if (primary != null) ...[
                      Text(
                        l.termUsedRemaining(
                          primary.sessionsUsed,
                          primary.sessionsRemaining,
                          primary.packageSize,
                        ),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        primary.waitsForFirstClass
                            ? voucherUntilText(l, primary)
                            : l.termValidUntil(_displayDate(primary.deadlineDate)),
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ] else
                      Text(
                        activePackages == 0
                            ? l.termNoActiveInRange
                            : l.termActivePackages(activePackages),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      l.termChargedOnConclude,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.card_membership, color: AppColors.navy),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.termSessionsLeft(remaining),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      activePackages == 0
                          ? l.termNoActiveInRangeShort
                          : l.termActivePackages(activePackages),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l.termDeductOnConclude,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!compact && terms.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...terms.take(3).map((term) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        term.waitsForFirstClass
                            ? '${l.termSessionsCount(term.packageSize)} · ${voucherUntilText(l, term)}'
                            : l.termRowLabel(
                                term.packageSize,
                                _displayDate(term.startDate),
                                _displayDate(term.deadlineDate),
                              ),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      l.historyRemaining(term.sessionsRemaining),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: term.isActive && term.isWithinTermDates
                            ? AppColors.teal
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class ClassTermPackagesList extends StatelessWidget {
  const ClassTermPackagesList({
    super.key,
    required this.terms,
    this.visitsByTermId = const {},
    this.invoicesById = const {},
    this.allowManage = false,
  });

  final List<StudentClassTerm> terms;
  final Map<String, List<AttendanceRecord>> visitsByTermId;

  /// The student's invoices, to show whether each term is paid.
  final Map<String, Invoice> invoicesById;
  final bool allowManage;

  (String, Color) _paymentLine(AppLocalizations l, StudentClassTerm term) {
    final inv = invoicesById[term.sourceInvoiceId];
    if (inv == null) {
      return (l.termNoPaymentRecorded, AppColors.textSecondary);
    }
    if (inv.isPaid) {
      final when = inv.paidAt == null
          ? ''
          : ' · ${_displayDate(inv.paidAt!.toIso8601String())}';
      return (
        '${l.termPaidLine(formatRupiah(inv.amount), inv.methodLocalized(l).toLowerCase())}$when',
        AppColors.success
      );
    }
    return (l.termPendingPayment(formatRupiah(inv.amount)), AppColors.error);
  }

  Future<void> _editTerm(BuildContext context, StudentClassTerm term) async {
    final days = term.validDays > 0
        ? term.validDays
        : (await context.read<FirestoreService>().watchPricing().first)
            .validDaysFor(term.packageSize);
    if (!context.mounted) return;
    final result = await showDialog<
        ({
          DateTime start,
          DateTime? deadline,
          int sessionsRemaining,
        })>(
      context: context,
      builder: (ctx) => _EditClassTermDialog(term: term, validDays: days),
    );

    if (result == null || !context.mounted) return;

    try {
      await context.read<FirestoreService>().updateClassTerm(
            termId: term.id,
            startDate: result.start,
            deadlineDate: result.deadline,
            validDays: days,
            sessionsRemaining: result.sessionsRemaining,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.termUpdated)),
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

  Future<void> _deleteTerm(BuildContext context, StudentClassTerm term) async {
    final l = context.l10n;
    final reason = await showVoucherDeleteDialog(
      context,
      title: l.termDeleteTitle,
      body: l.termDeleteBody(term.packageSize, term.sessionsRemaining),
    );
    if (reason == null || !context.mounted) return;

    try {
      await context.read<FirestoreService>().deleteClassTerm(term.id, reason: reason);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.termDeleted)),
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
    final l = context.l10n;
    if (terms.isEmpty) {
      return AppCard(
        child: Text(
          l.termNoPackages,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      );
    }

    // Owner 2026-12-11: the voucher in use first (classes are taken from
    // it), then the ones waiting their turn, then used-up and expired ones.
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final inUseId = voucherInUseId(terms, today);
    final ordered = vouchersInOrder(terms, today);
    final isAdmin = context.read<AuthService>().appUser?.isAdmin ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (terms.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l.voucherInUseHelp,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5, height: 1.4),
            ),
          ),
        ...ordered.map((term) {
        final inRange = term.isWithinTermDates;
        final visits = visitsByTermId[term.id] ?? const <AttendanceRecord>[];
        final usedFromHistory = visits.length;
        final inUse = term.id == inUseId;
        final waiting = !inUse &&
            term.status == StudentClassTerm.statusActive &&
            term.sessionsRemaining > 0 &&
            (term.deadlineDate.isEmpty || term.deadlineDate.compareTo(today) >= 0);
        final code = term.voucherCode ?? '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            onTap: isAdmin ? () => context.push('/admin/vouchers/${term.id}') : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (code.isNotEmpty)
                            Text(
                              code,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          Text(
                            term.nameChinese.isNotEmpty
                                ? term.nameChinese
                                : l.termPackageTitle(term.packageSize),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (inUse)
                            StatusPill(label: l.voucherInUse, color: AppColors.success)
                          else if (waiting)
                            StatusPill(label: l.voucherWaiting, color: AppColors.chipBlueFg)
                          else if (term.isExpired)
                            StatusPill(label: l.adminVouchersStatusExpired, color: AppColors.error),
                        ],
                      ),
                    ),
                    if (isAdmin)
                      IconButton(
                        icon: const Icon(Icons.history, size: 20),
                        tooltip: l.voucherOpen,
                        onPressed: () => context.push('/admin/vouchers/${term.id}'),
                      ),
                    if (allowManage) ...[
                      // 2026-12-09: sessions and dates are the admin's
                      // (the rules refuse a teacher's change).
                      if (context.read<AuthService>().appUser?.isAdmin ?? false)
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: l.termEdit,
                          onPressed: () => _editTerm(context, term),
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        color: AppColors.error,
                        tooltip: l.termDeleteTooltip,
                        onPressed: () => _deleteTerm(context, term),
                      ),
                    ],
                  ],
                ),
                Text(
                  term.waitsForFirstClass
                      ? voucherUntilText(l, term)
                      : l.termStartDeadline(
                          _displayDate(term.startDate),
                          _displayDate(term.deadlineDate),
                        ),
                  style: TextStyle(
                    color: inRange ? AppColors.textSecondary : AppColors.error,
                    fontSize: 12,
                  ),
                ),
                if (!inRange)
                  Text(
                    l.termOutsideDates,
                    style: TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Builder(builder: (context) {
                  final (label, color) = _paymentLine(l, term);
                  return Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      l.termRemainingOf(
                          term.sessionsRemaining, term.packageSize),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: term.isActive && inRange
                            ? AppColors.teal
                            : AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      term.isActive
                          ? l.historyStatusActive
                          : l.historyStatusUsedUp,
                      style: TextStyle(
                        fontSize: 12,
                        color: term.isActive
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _TermVisitHistory(visits: visits, usedCount: usedFromHistory),
              ],
            ),
          ),
        );
      }),
      ],
    );
  }
}

class _TermVisitHistory extends StatelessWidget {
  const _TermVisitHistory({
    required this.visits,
    required this.usedCount,
  });

  final List<AttendanceRecord> visits;
  final int usedCount;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.termClassesAttended(usedCount),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        if (visits.isEmpty)
          Text(
            l.termNoClassesCharged,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          )
        else
          ...visits.map((record) {
            final parsed = DateTime.tryParse(record.sessionDate);
            final dateLabel = parsed != null
                ? DateFormat('EEE, d MMM yyyy').format(parsed)
                : record.sessionDate;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          [
                            if (record.sessionTitle.isNotEmpty)
                              record.sessionTitle,
                            record.timeRangeLabel,
                          ].join(' · '),
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '−1',
                    style: TextStyle(
                      color: AppColors.teal,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class ClassAttendanceHistoryList extends StatelessWidget {
  const ClassAttendanceHistoryList({super.key, required this.records});

  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (records.isEmpty) {
      return AppCard(
        child: Text(
          l.termNoConcludedVisits,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return Column(
      children: records.map((record) {
        final parsed = DateTime.tryParse(record.sessionDate);
        final dateLabel = parsed != null
            ? DateFormat('EEE, d MMM yyyy').format(parsed)
            : record.sessionDate;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.sessionTitle.isNotEmpty
                            ? record.sessionTitle
                            : l.termClassFallback,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '$dateLabel · ${record.timeRangeLabel}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  l.termMinusOneSession,
                  style: TextStyle(
                    color: AppColors.teal,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _EditClassTermDialog extends StatefulWidget {
  const _EditClassTermDialog({required this.term, required this.validDays});

  final StudentClassTerm term;
  final int validDays;

  @override
  State<_EditClassTermDialog> createState() => _EditClassTermDialogState();
}

class _EditClassTermDialogState extends State<_EditClassTermDialog> {
  late DateTime _start;
  late DateTime _deadline;
  late bool _firstClass = widget.term.waitsForFirstClass;
  late final TextEditingController _remainingController;

  @override
  void initState() {
    super.initState();
    _start = DateTime.tryParse(widget.term.startDate) ?? DateTime.now();
    _deadline = DateTime.tryParse(widget.term.deadlineDate) ??
        _start.add(Duration(days: widget.validDays));
    _remainingController = TextEditingController(
      text: '${widget.term.sessionsRemaining}',
    );
  }

  @override
  void dispose() {
    _remainingController.dispose();
    super.dispose();
  }

  void _save() {
    final remaining = int.tryParse(_remainingController.text.trim());
    if (remaining == null ||
        remaining < 0 ||
        remaining > widget.term.packageSize) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.termRemainingRangeError(widget.term.packageSize),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    Navigator.pop(context, (
      start: _start,
      deadline: _firstClass ? null : _deadline,
      sessionsRemaining: remaining,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.termEditTitle(widget.term.packageSize)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Only before a class was used; later the dates are known.
            if (widget.term.sessionsUsed == 0 || widget.term.waitsForFirstClass)
              FirstClassSwitch(
                value: _firstClass,
                days: widget.validDays,
                onChanged: (v) => setState(() => _firstClass = v),
              ),
            if (!_firstClass) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.termStartDate),
              subtitle: Text(_formatDateKey(_start)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _start,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (picked != null) {
                  setState(() {
                    _start = picked;
                    if (_deadline.isBefore(_start)) _deadline = _start;
                  });
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.termDeadlineDate),
              subtitle: Text(_formatDateKey(_deadline)),
              trailing: const Icon(Icons.event_outlined),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _deadline.isBefore(_start) ? _start : _deadline,
                  firstDate: _start,
                  lastDate: DateTime(2035),
                );
                if (picked != null) setState(() => _deadline = picked);
              },
            ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _remainingController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l.termSessionsRemaining,
                helperText: l.termOutOfPackage(widget.term.packageSize),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l.termSave),
        ),
      ],
    );
  }
}

class AddClassTermButton extends StatelessWidget {
  const AddClassTermButton({
    super.key,
    required this.studentId,
    this.onAdded,
  });

  final String studentId;
  final VoidCallback? onAdded;

  Future<void> _showAddDialog(BuildContext context) async {
    final teacherId = context.read<AuthService>().appUser?.uid;
    if (teacherId == null) return;
    final l = context.l10n;

    final packageSize = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.termAddTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.termAddBody),
            const SizedBox(height: 16),
            for (final size in AppConstants.termSizes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, size),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                  ),
                  child: Text(l.termSessionsCount(size)),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonCancel),
          ),
        ],
      ),
    );

    if (packageSize == null || !context.mounted) return;

    // The Price list's validity (2 months), not 3 or 6 months as before.
    final validDays = (await context.read<FirestoreService>().watchPricing().first)
        .validDaysFor(packageSize);
    if (!context.mounted) return;
    final dates = await _pickTermDates(
      context,
      initialStart: DateTime.now(),
      validDays: validDays,
    );
    if (dates == null || !context.mounted) return;

    try {
      final firestore = context.read<FirestoreService>();
      final termId = await firestore.createClassTermPackage(
        studentId: studentId,
        packageSize: packageSize,
        createdByTeacherId: teacherId,
        startDate: dates.start,
        deadlineDate: dates.deadline,
        validDays: validDays,
      );
      // Every voucher needs a payment: record a pending cash/transfer
      // invoice for the admin to settle (Payments → Mark as paid).
      String paymentNote = '';
      try {
        final pricing = await firestore.watchPricing().first;
        final item = pricing.itemForSessions(packageSize);
        final student = await firestore.getUser(studentId);
        if (item != null && student != null) {
          final invoiceId = await firestore.createManualInvoice(
            student: student,
            item: item,
            createdBy: teacherId,
            dueDate: DateTime.now().add(const Duration(days: 7)),
            classTermId: termId,
          );
          await firestore.linkClassTermToInvoice(
            termId: termId,
            invoiceId: invoiceId,
          );
          paymentNote =
              ' ${l.termPaymentNoteRecorded(formatRupiah(item.price))}';
        } else {
          paymentNote = ' ${l.termPaymentNoteNoItem(packageSize)}';
        }
      } catch (e) {
        paymentNote = ' ${l.termPaymentNoteFailed(friendlyError(e))}';
      }
      onAdded?.call();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${l.termAdded(packageSize)}$paymentNote'),
          ),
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
    return FilledButton.icon(
      onPressed: () => _showAddDialog(context),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.termAddButton),
      style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
    );
  }
}

class StudentHomeTermBalance extends StatelessWidget {
  const StudentHomeTermBalance({super.key, required this.studentId});

  final String studentId;

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();

    return StreamBuilder<List<StudentClassTerm>>(
      stream: firestore.watchStudentClassTerms(studentId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const AppCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          );
        }

        if (snap.hasError) {
          return AppCard(
            child: Text(
              snap.error.toString(),
              style: TextStyle(color: AppColors.error),
            ),
          );
        }

        return ClassTermBalanceCard(
          terms: snap.data ?? [],
          emphasized: true,
        );
      },
    );
  }
}

class StudentClassTermSection extends StatelessWidget {
  const StudentClassTermSection({
    super.key,
    required this.studentId,
    this.showAddButton = false,
    this.allowManage = false,
  });

  final String studentId;
  final bool showAddButton;
  final bool allowManage;

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();

    return StreamBuilder<List<StudentClassTerm>>(
      stream: firestore.watchStudentClassTerms(studentId),
      builder: (context, termsSnap) {
        final terms = termsSnap.data ?? [];

        return StreamBuilder<List<AttendanceRecord>>(
          stream: firestore.watchCreditedClassHistory(studentId),
          builder: (context, historySnap) {
            final history = historySnap.data ?? [];
            final visitsByTermId = firestore.visitsByTermId(history);
            return StreamBuilder<List<Invoice>>(
              stream: firestore.watchStudentInvoices(studentId),
              builder: (context, invSnap) {
                final invoicesById = {
                  for (final i in invSnap.data ?? const <Invoice>[]) i.id: i,
                };
                return _body(
                  context,
                  termsSnap: termsSnap,
                  terms: terms,
                  history: history,
                  visitsByTermId: visitsByTermId,
                  invoicesById: invoicesById,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _body(
    BuildContext context, {
    required AsyncSnapshot<List<StudentClassTerm>> termsSnap,
    required List<StudentClassTerm> terms,
    required List<AttendanceRecord> history,
    required Map<String, List<AttendanceRecord>> visitsByTermId,
    required Map<String, Invoice> invoicesById,
  }) {
    {
      {
        {
          {
            final l = context.l10n;
            final unlinkedVisits = history
                .where(
                  (r) => r.classTermId == null || r.classTermId!.isEmpty,
                )
                .toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: l.termPaidTermsTitle,
                  action: showAddButton
                      ? AddClassTermButton(studentId: studentId)
                      : null,
                ),
                if (termsSnap.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  ClassTermBalanceCard(terms: terms),
                  const SizedBox(height: 16),
                  Text(
                    l.termPackagesTitle,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClassTermPackagesList(
                    terms: terms,
                    visitsByTermId: visitsByTermId,
                    invoicesById: invoicesById,
                    allowManage: allowManage,
                  ),
                  if (unlinkedVisits.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    SectionHeader(
                      title: l.termOtherVisits(unlinkedVisits.length),
                    ),
                    ClassAttendanceHistoryList(records: unlinkedVisits),
                  ],
                ],
              ],
            );
          }
        }
      }
    }
  }
}

/// Owner 2026-12-01: asks before deleting a voucher, with the reason the
/// invoice it came from is discarded with. Returns the reason, or null.
Future<String?> showVoucherDeleteDialog(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final l = context.l10n;
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(body),
              const SizedBox(height: 10),
              Text(
                l.voucherDeleteInvoiceNote,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                autofocus: true,
                maxLength: 300,
                maxLines: 2,
                onChanged: (_) => setLocal(() {}),
                decoration: InputDecoration(
                  labelText: l.invoiceDiscardReason,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: reason.text.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, reason.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.termDelete),
          ),
        ],
      ),
    ),
  );
}
