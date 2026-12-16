import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../models/student_class_term.dart';
import '../../models/voucher_timeline.dart';
import '../../services/timetable_service.dart';
import 'voucher_detail_view_model.dart';

/// Owner 2026-12-11: one voucher as a history. The summary (sessions used,
/// booked and left, validity, payment), then every class it paid for with
/// the date, the teacher, the classmates and the teacher's note. The admin
/// removes a class charged by mistake or adds one that is missing.
class VoucherDetailPage extends StatefulWidget {
  const VoucherDetailPage({
    super.key,
    required this.termId,
    this.embedded = false,
    this.source,
  });

  final String termId;
  final bool embedded;

  /// A fake in tests; Firestore otherwise.
  final VoucherDetailSource? source;

  @override
  State<VoucherDetailPage> createState() => _VoucherDetailPageState();
}

class _VoucherDetailPageState extends State<VoucherDetailPage> {
  late final VoucherDetailViewModel _vm = VoucherDetailViewModel(
    termId: widget.termId,
    source: widget.source ?? FirestoreVoucherDetailSource(),
  )..start();

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  static String _todayKey() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  String _errorText(String reason) {
    final l = context.l10n;
    return switch (reason) {
      'already_charged' => l.voucherErrAlreadyCharged,
      'no_sessions' => l.voucherErrNoSessions,
      'future' => l.voucherErrFuture,
      'expired' => l.voucherErrExpired,
      'cancelled' => l.voucherErrCancelled,
      _ => reason,
    };
  }

  void _snack(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? AppColors.error : null,
    ));
  }

  Future<void> _remove(VoucherEvent e) async {
    final l = context.l10n;
    final info = _vm.classInfo[e.sessionId];
    final title = info?.title.isNotEmpty == true ? info!.title : e.title;
    final reason = await _askReason(
      title: l.voucherRemoveTitle,
      body: l.voucherRemoveBody(AppDates.isoDay(e.dateKey), title),
      confirm: l.voucherRemoveConfirm,
      danger: true,
    );
    if (reason == null) return;
    final err = await _vm.remove(e, reason);
    err == null ? _snack(l.voucherRemoveDone) : _snack(_errorText(err), error: true);
  }

  Future<String?> _askReason({
    required String title,
    required String body,
    required String confirm,
    bool danger = false,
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
                Text(body, style: const TextStyle(height: 1.4)),
                const SizedBox(height: 14),
                TextField(
                  controller: reason,
                  autofocus: true,
                  maxLength: 300,
                  maxLines: 2,
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(
                    labelText: l.voucherReasonLabel,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.commonCancel)),
            FilledButton(
              style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.error) : null,
              onPressed: reason.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, reason.text.trim()),
              child: Text(confirm),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _add() async {
    final l = context.l10n;
    final picked = await showDialog<({String sessionId, String status, String reason})>(
      context: context,
      builder: (_) => _AddClassDialog(vm: _vm),
    );
    if (picked == null) return;
    final err = await _vm.add(picked.sessionId, picked.status, picked.reason);
    err == null ? _snack(l.voucherAddDone) : _snack(_errorText(err), error: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final t = _vm.term;
        final code = (t?.voucherCode ?? '').isNotEmpty ? t!.voucherCode! : '';
        return ShellNestedPage(
          embedded: widget.embedded,
          title: code.isEmpty ? l.voucherOpen : l.voucherPageTitle(code),
          actions: [
            if (t != null)
              IconButton(
                tooltip: l.adminVouchersEdit,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push('/admin/vouchers/${t.id}/edit'),
              ),
          ],
          child: _body(context, t),
        );
      },
    );
  }

  Widget _body(BuildContext context, StudentClassTerm? t) {
    final l = context.l10n;
    if (_vm.loading && t == null) return const Center(child: CircularProgressIndicator());
    if (_vm.error != null && t == null) {
      return Center(child: Text(_vm.error!, style: TextStyle(color: AppColors.error)));
    }
    if (t == null) {
      return Center(
        child: Text(l.adminVoucherFormNotFound, style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    final today = _todayKey();
    final canAdd = t.status != 'expired';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _SummaryCard(vm: _vm, term: t, today: today),
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.history, size: 20, color: AppColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.voucherClassHistory,
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                ),
                if (canAdd)
                  FilledButton.tonalIcon(
                    onPressed: _add,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l.voucherAddClass),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_vm.loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_vm.events.isEmpty)
              AppCard(
                child: Text(l.voucherNoEvents, style: TextStyle(color: AppColors.textSecondary)),
              )
            else
              for (final e in _vm.events)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _EventTile(
                    event: e,
                    info: _vm.classInfo[e.sessionId],
                    classmates: _vm.classmates[e.sessionId],
                    note: _vm.notes[e.sessionId] ?? '',
                    stay: _vm.stays[e.sessionId],
                    onOpenClass: e.sessionId.isEmpty
                        ? null
                        : () => context.push('/admin/session/${e.sessionId}'),
                    onRemove: e.canRemove ? () => _remove(e) : null,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Code, student, the sessions bar, four figures and the payment.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.vm, required this.term, required this.today});

  final VoucherDetailViewModel vm;
  final StudentClassTerm term;
  final String today;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = term;
    final used = t.sessionsUsed.clamp(0, 999);
    final booked = t.sessionsBooked.clamp(0, t.sessionsRemaining);
    final free = (t.sessionsRemaining - booked).clamp(0, 999);
    final days = t.daysLeft();
    final expired = t.status == 'expired';
    final (statusLabel, statusColor) = expired
        ? (l.adminVouchersStatusExpired, AppColors.error)
        : switch (t.voucherStatusLabel) {
            'depleted' => (l.adminVouchersStatusDepleted, AppColors.textSecondary),
            'low' => (l.adminVouchersStatusLow, AppColors.chipAmberFg),
            _ => (l.adminVouchersStatusActive, AppColors.success),
          };
    final inv = vm.invoice;
    final payment = t.isFromBeforeApp
        ? (l.adminVouchersBeforeApp, AppColors.textSecondary)
        : !t.hasPayment
        ? (l.adminVouchersNoPayment, AppColors.error)
        : inv == null
            ? ('…', AppColors.textSecondary)
            : inv.isPaid
                ? (
                    inv.paidAt == null ? l.adminInvoicesStatusPaid : l.voucherPaidOn(AppDates.day(inv.paidAt!)),
                    AppColors.success
                  )
                : (l.adminVouchersPendingPayment, AppColors.chipAmberFg);
    final validLine = expired || (days != null && days < 0)
        ? l.voucherHasEnded
        : days == 0
            ? l.voucherEndsToday
            : days == null
                ? ''
                : l.voucherDaysLeft(days);

    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'VOUCHER',
                    style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    t.voucherCode ?? '—',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusPill(label: statusLabel, color: statusColor),
                      StatusPill(
                        label: t.nameChinese.isNotEmpty
                            ? t.nameChinese
                            : l.termSessionsCount(t.packageSize),
                        color: AppColors.navy,
                      ),
                      StatusPill(label: payment.$1, color: payment.$2),
                    ],
                  ),
                ],
              ),
              if (vm.studentLabel.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => context.push('/admin/users/${t.studentId}'),
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: Text(vm.studentLabel),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${t.sessionsRemaining}',
                style: TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.textPrimary, height: 1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.voucherOfTotalSuffix(t.packageSize),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SessionsBar(used: used, booked: booked, free: free),
          const SizedBox(height: 18),
          LayoutBuilder(builder: (context, c) {
            final tiles = [
              _Figure(label: l.voucherStatUsed, value: '$used', dot: AppColors.navy),
              _Figure(label: l.voucherStatBooked, value: '$booked', dot: AppColors.chipAmberFg),
              _Figure(label: l.voucherStatLeft, value: '$free', dot: AppColors.border),
              _Figure(
                label: l.voucherStatValidUntil,
                value: t.waitsForFirstClass ? '—' : AppDates.isoDay(t.deadlineDate),
                caption: [
                  if (t.waitsForFirstClass)
                    l.voucherFromFirstClass(t.validDays)
                  else
                    l.voucherStartsOn(AppDates.isoDay(t.startDate)),
                  if (validLine.isNotEmpty) validLine,
                ].join(' · '),
                captionColor: expired || (days != null && days < 0) ? AppColors.error : null,
              ),
            ];
            final perRow = c.maxWidth >= 640 ? 4 : 2;
            final w = (c.maxWidth - (perRow - 1) * 12) / perRow;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final tile in tiles) SizedBox(width: w, child: tile)],
            );
          }),
          if ((t.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(t.notes!,
                style: TextStyle(
                    color: AppColors.textSecondary, fontStyle: FontStyle.italic, fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

class _SessionsBar extends StatelessWidget {
  const _SessionsBar({required this.used, required this.booked, required this.free});

  final int used;
  final int booked;
  final int free;

  @override
  Widget build(BuildContext context) {
    final total = used + booked + free;
    if (total == 0) return const SizedBox(height: 10);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            if (used > 0) Expanded(flex: used, child: Container(color: AppColors.navy)),
            if (booked > 0)
              Expanded(flex: booked, child: Container(color: AppColors.chipAmberFg)),
            if (free > 0)
              Expanded(
                  flex: free,
                  child: Container(color: AppColors.border.withValues(alpha: 0.9))),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    this.dot,
    this.caption = '',
    this.captionColor,
  });

  final String label;
  final String value;
  final Color? dot;
  final String caption;
  final Color? captionColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (dot != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          if (caption.isNotEmpty)
            Text(caption,
                style: TextStyle(fontSize: 11.5, color: captionColor ?? AppColors.textSecondary)),
        ],
      ),
    );
  }
}

/// One line of the history: a date block, then the class with its people.
class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.info,
    required this.classmates,
    required this.note,
    required this.onOpenClass,
    required this.onRemove,
    this.stay,
  });

  /// Owner 2026-12-16: (minutes stayed, class length) when shorter.
  final (int, int)? stay;

  final VoucherEvent event;
  final VoucherClassInfo? info;
  final List<VoucherClassmate>? classmates;
  final String note;
  final VoidCallback? onOpenClass;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final e = event;
    final date = DateTime.tryParse(e.dateKey);
    final dateBlock = SizedBox(
      width: 58,
      child: Column(
        children: [
          Text(date == null ? '—' : '${date.day}',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary, height: 1.1)),
          Text(date == null ? '' : DateFormat('MMM y', l.localeName).format(date),
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          Text(date == null ? '' : DateFormat('EEE', l.localeName).format(date),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );

    if (!e.isClass) {
      final bought = e.kind == VoucherEventKind.purchase;
      return AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            dateBlock,
            const SizedBox(width: 12),
            Icon(bought ? Icons.add_card_outlined : Icons.event_busy_outlined,
                color: bought ? AppColors.success : AppColors.error, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                bought ? l.voucherEventBought(e.sessions) : l.voucherEventExpired(-e.sessions),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final title = (info?.title.isNotEmpty ?? false) ? info!.title : e.title;
    final start = info?.startMinutes ?? e.startMinutes;
    final end = info?.endMinutes ?? e.endMinutes;
    String clock(int m) =>
        '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    final timeLine = [
      if (end > 0) '${clock(start)}–${clock(end)}',
      if ((info?.room ?? '').isNotEmpty) info!.room,
    ].join(' · ');
    final (statusLabel, statusColor) = e.kind == VoucherEventKind.booked
        ? (l.voucherEventBooked, AppColors.chipBlueFg)
        : e.removed
            ? (l.voucherEventRemoved, AppColors.error)
            : switch (e.status) {
                AttendanceRecord.izin => (l.attendanceExcused, AppColors.textSecondary),
                AttendanceRecord.alpa => (l.attendanceAbsent, AppColors.error),
                _ => (l.attendancePresent, AppColors.success),
              };
    final mates = classmates;

    return Opacity(
      opacity: e.removed ? 0.62 : 1,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        onTap: onOpenClass,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            dateBlock,
            Container(
              width: 1,
              height: 52,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: AppColors.border,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? '—' : title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      decoration: e.removed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (timeLine.isNotEmpty || (info?.teachers ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        [
                          if (timeLine.isNotEmpty) timeLine,
                          if ((info?.teachers ?? '').isNotEmpty) l.voucherEventTeacher(info!.teachers),
                        ].join('  ·  '),
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPill(label: statusLabel, color: statusColor),
                      if (e.kind == VoucherEventKind.classTaken && !e.removed)
                        StatusPill(
                          label: e.usedSession ? l.voucherEventUsedSession : l.voucherEventNoSession,
                          color: e.usedSession ? AppColors.navy : AppColors.textSecondary,
                        ),
                      if (stay != null && !e.removed)
                        StatusPill(
                          label: l.stayOfClass(stayLabel(stay!.$1), stayLabel(stay!.$2)),
                          color: AppColors.chipAmberFg,
                        ),
                    ],
                  ),
                  if (mates != null) ...[
                    const SizedBox(height: 10),
                    Text(l.voucherEventWith,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.3)),
                    const SizedBox(height: 4),
                    if (mates.isEmpty)
                      Text(l.voucherEventAlone,
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final m in mates) _MateChip(mate: m)],
                      ),
                  ],
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.chipAmberBg.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                        border: Border(left: BorderSide(color: AppColors.chipAmberFg, width: 3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.voucherEventTeacherNote,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.chipAmberFg)),
                          const SizedBox(height: 2),
                          Text(note, style: const TextStyle(fontSize: 13, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                  if (e.removed && e.removedReason.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l.voucherEventRemovedBy(
                            e.removedByName.isEmpty ? 'Admin' : e.removedByName, e.removedReason),
                        style: TextStyle(
                            fontSize: 12, color: AppColors.error, fontStyle: FontStyle.italic),
                      ),
                    ),
                  if (e.addedByAdmin && e.addedReason.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        l.voucherEventAddedBy(
                            e.addedByName.isEmpty ? 'Admin' : e.addedByName, e.addedReason),
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontStyle: FontStyle.italic),
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: l.adminUsersColActions,
              icon: Icon(Icons.more_vert, color: AppColors.textSecondary),
              onSelected: (v) {
                if (v == 'open') onOpenClass?.call();
                if (v == 'remove') onRemove?.call();
              },
              itemBuilder: (_) => [
                if (onOpenClass != null)
                  PopupMenuItem(
                    value: 'open',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.open_in_new, size: 18),
                      title: Text(l.voucherOpenClass),
                    ),
                  ),
                if (onRemove != null)
                  PopupMenuItem(
                    value: 'remove',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.remove_circle_outline, size: 18, color: AppColors.error),
                      title: Text(l.voucherRemoveAction, style: TextStyle(color: AppColors.error)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MateChip extends StatelessWidget {
  const _MateChip({required this.mate});

  final VoucherClassmate mate;

  @override
  Widget build(BuildContext context) {
    final color = switch (mate.status) {
      AttendanceRecord.hadir => AppColors.success,
      AttendanceRecord.alpa => AppColors.error,
      'booked' => AppColors.chipBlueFg,
      _ => AppColors.textSecondary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(mate.name, style: const TextStyle(fontSize: 12.5)),
        ],
      ),
    );
  }
}

/// Pick a day, a class held that day, present or absent, and a reason.
class _AddClassDialog extends StatefulWidget {
  const _AddClassDialog({required this.vm});

  final VoucherDetailViewModel vm;

  @override
  State<_AddClassDialog> createState() => _AddClassDialogState();
}

class _AddClassDialogState extends State<_AddClassDialog> {
  DateTime _day = DateTime.now();
  List<ClassSession>? _classes;
  String? _sessionId;
  String _status = AttendanceRecord.hadir;
  late final Stream<SchedulingRules> _rules = TimetableService().watchSettings();
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _classes = null;
      _sessionId = null;
    });
    final list = await widget.vm.classesOn(DateFormat('yyyy-MM-dd').format(_day));
    if (mounted) setState(() => _classes = list);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (d == null) return;
    _day = d;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final classes = _classes;
    final ready = _sessionId != null && _reason.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(l.voucherAddTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.voucherAddHelp,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _pickDay,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('${l.voucherAddDate}: ${AppDates.dayWithWeekday(_day)}'),
              ),
              const SizedBox(height: 12),
              Text(l.voucherAddPickClass, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (classes == null)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (classes.isEmpty)
                Text(l.voucherAddNoClasses, style: TextStyle(color: AppColors.textSecondary))
              else
                RadioGroup<String>(
                  groupValue: _sessionId,
                  onChanged: (v) => setState(() => _sessionId = v),
                  child: Column(
                    children: [
                      for (final s in classes)
                        RadioListTile<String>(
                          value: s.id,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.sessionTitle),
                          subtitle: Text([
                            s.timeRangeLabel,
                            if (s.teachersLabel.isNotEmpty) s.teachersLabel,
                          ].join(' · ')),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              // Absent uses a session only with the thesis rule (owner
              // 2026-12-14), so the choice shows only then.
              StreamBuilder<SchedulingRules>(
                stream: _rules,
                builder: (context, rules) => rules.data?.absentUsesSession != true
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                                value: AttendanceRecord.hadir, label: Text(l.attendancePresent)),
                            ButtonSegment(
                                value: AttendanceRecord.alpa, label: Text(l.attendanceAbsent)),
                          ],
                          selected: {_status},
                          onSelectionChanged: (v) => setState(() => _status = v.first),
                        ),
                      ),
              ),
              TextField(
                controller: _reason,
                maxLength: 300,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l.voucherReasonLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.commonCancel)),
        FilledButton(
          onPressed: ready
              ? () => Navigator.pop(context,
                  (sessionId: _sessionId!, status: _status, reason: _reason.text.trim()))
              : null,
          child: Text(l.voucherAddConfirm),
        ),
      ],
    );
  }
}
