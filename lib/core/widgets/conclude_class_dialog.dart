import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/board_check.dart';

export '../../models/board_check.dart';
import '../../services/firestore_service.dart';
import '../../services/timetable_service.dart';
import '../theme/app_theme.dart';

/// Attendance check before a class is concluded.
///
/// Lists every joined student with Present / Not here. Who did not come is
/// taken off the class and loses no session (owner 2026-12-14). With
/// `absentUsesSession` on (the thesis rule) it is Hadir / Izin / Alpa, where
/// Hadir and Alpa use one session and Izin does not. Returns `studentId → status` for every listed student, or null when
/// the teacher cancels.
class ConcludeClassDialog extends StatefulWidget {
  const ConcludeClassDialog({
    super.key,
    required this.sessionId,
    required this.sessionTitle,
  });

  final String sessionId;
  final String sessionTitle;

  static Future<Map<String, String>?> show(
    BuildContext context, {
    required String sessionId,
    required String sessionTitle,
  }) async =>
      (await showWithBoard(context, sessionId: sessionId, sessionTitle: sessionTitle))
          ?.statuses;

  /// The statuses plus the attendance-board comparison.
  static Future<BoardCheck?> showWithBoard(
    BuildContext context, {
    required String sessionId,
    required String sessionTitle,
  }) {
    return showDialog<BoardCheck>(
      context: context,
      builder: (_) => ConcludeClassDialog(
        sessionId: sessionId,
        sessionTitle: sessionTitle,
      ),
    );
  }

  @override
  State<ConcludeClassDialog> createState() => _ConcludeClassDialogState();
}

class _ConcludeClassDialogState extends State<ConcludeClassDialog> {
  final Map<String, String> _statuses = {};
  final Map<String, bool> _board = {};
  final _extras = TextEditingController();
  final _note = TextEditingController();
  List<AttendanceRecord> _pending = const [];
  Map<String, String> _names = const {};

  @override
  void dispose() {
    _extras.dispose();
    _note.dispose();
    super.dispose();
  }
  bool _absentUses = false;
  late final Stream<SchedulingRules> _rules = TimetableService().watchSettings();
  late final Stream<List<AppUser>> _students =
      context.read<FirestoreService>().watchAllStudents();

  String _statusFor(AttendanceRecord r) =>
      _valid(_statuses[r.studentId] ?? r.normalizedStatus ?? AttendanceRecord.hadir);

  /// Without the thesis rule there are two answers. "Not here" is sent as
  /// izin, which uses no session on any version of the server.
  String _valid(String status) =>
      _absentUses || status == AttendanceRecord.hadir ? status : AttendanceRecord.izin;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final firestore = context.read<FirestoreService>();
    return AlertDialog(
      // Pinned to the top: the rows stay in place while the board message
      // below them changes, so a tap never lands on the wrong button.
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(l.concludeTitle),
      content: SizedBox(
        width: 560,
        child: StreamBuilder<List<AppUser>>(
          stream: _students,
          builder: (context, studentsSnap) {
            final studentsById = {
              for (final s in studentsSnap.data ?? const <AppUser>[]) s.uid: s,
            };
            // Staff label (PLAN.md §3), falling back to the stored name.
            String nameOf(AttendanceRecord r) =>
                studentsById[r.studentId]?.staffLabel ??
                (r.studentName?.isNotEmpty == true
                    ? r.studentName!
                    : l.commonStudent);
            return StreamBuilder<SchedulingRules>(
              stream: _rules,
              builder: (context, rules) {
                _absentUses = rules.data?.absentUsesSession ?? false;
                return _attendanceList(context, firestore, nameOf);
              },
            );
          },
        ),
      ),
      actions: _actions(context),
    );
  }

  Widget _attendanceList(
    BuildContext context,
    FirestoreService firestore,
    String Function(AttendanceRecord) nameOf,
  ) {
    final l = context.l10n;
    return StreamBuilder<List<AttendanceRecord>>(
      stream: firestore.watchSessionAttendance(widget.sessionId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final pending = (snap.data ?? const [])
            .where((r) => r.inClass && !r.sessionCredited && !r.closed)
            .toList()
          ..sort((a, b) => nameOf(a).compareTo(nameOf(b)));

        final charged = pending
            .where((r) => _statusFor(r) != AttendanceRecord.izin)
            .length;
        _pending = pending;
        _names = {for (final r in pending) r.studentId: nameOf(r)};
        final diff = BoardCheck.differences(
          statusById: {for (final r in pending) r.studentId: _statusFor(r)},
          board: _board,
          nameById: _names,
          extras: _extras.text,
        );
        final diffCount = diff.presentNotSigned.length + diff.signedNotPresent.length +
            diff.notBooked.length;

        // Everything scrolls together: on a phone the list used to shrink to
        // one student.
        return SingleChildScrollView(
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.sessionTitle,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              _absentUses ? l.concludeHint : l.concludeHintCame,
              style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.4),
            ),
            const SizedBox(height: 12),
            if (pending.isEmpty)
              Text(
                l.concludeNoStudents,
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              for (final (i, r) in pending.indexed) ...[
                if (i > 0) const Divider(height: 12),
                _studentRow(context, r, nameOf(r)),
              ],
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l.concludeChargeSummary(charged, pending.length),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 12),
            Text(l.boardTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(l.boardHelp,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4)),
            const SizedBox(height: 6),
            TextField(
              controller: _extras,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                labelText: l.boardExtrasLabel,
                hintText: l.boardExtrasHint,
              ),
            ),
            const SizedBox(height: 8),
            if (diffCount == 0)
              Text(l.boardMatches,
                  style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700))
            else
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.boardDifferences(diffCount),
                        style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
                    if (diff.presentNotSigned.isNotEmpty)
                      Text('• ${l.boardPresentNotSigned}: ${diff.presentNotSigned.join(', ')}'),
                    if (diff.signedNotPresent.isNotEmpty)
                      Text('• ${l.boardSignedNotPresent}: ${diff.signedNotPresent.join(', ')}'),
                    if (diff.notBooked.isNotEmpty)
                      Text('• ${l.boardNotBooked}: ${diff.notBooked.join(', ')}'),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLength: 1000,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                isDense: true,
                labelText: l.sessionNoteLabel,
                hintText: l.sessionNoteHint,
                helperText: l.sessionNoteHelper,
              ),
            ),
          ],
        ));
      },
    );
  }

  /// One student: the board tick, the name and the answer. On a phone the
  /// answer goes under the name, so the name is always there to read.
  Widget _studentRow(BuildContext context, AttendanceRecord r, String name) {
    final l = context.l10n;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final who = Row(
      children: [
        // Owner 2026-11-23: ticked when the name is on the attendance board
        // in the room.
        Tooltip(
          message: l.boardSigned,
          child: Checkbox(
            value: _board[r.studentId] == true,
            onChanged: (v) => setState(() => _board[r.studentId] = v ?? false),
          ),
        ),
        Expanded(
          child: Text(name, maxLines: narrow ? 2 : 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
    final answer = SegmentedButton<String>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: [
        ButtonSegment(value: AttendanceRecord.hadir, label: Text(l.attendancePresent)),
        ButtonSegment(
            value: AttendanceRecord.izin,
            label: Text(_absentUses ? l.attendanceExcused : l.attendanceNotHere)),
        if (_absentUses)
          ButtonSegment(value: AttendanceRecord.alpa, label: Text(l.attendanceAbsent)),
      ],
      selected: {_statusFor(r)},
      onSelectionChanged: (s) => setState(() => _statuses[r.studentId] = s.first),
    );
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [who, answer, const SizedBox(height: 4)],
      );
    }
    return Row(children: [Expanded(child: who), const SizedBox(width: 8), answer]);
  }

  List<Widget> _actions(BuildContext context) {
    final l = context.l10n;
    return [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l.commonCancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          BoardCheck(
            statuses: {
              for (final e in _statuses.entries) e.key: _valid(e.value),
              for (final r in _pending) r.studentId: _statusFor(r),
            },
            board: {for (final r in _pending) r.studentId: _board[r.studentId] == true},
            extras: _extras.text.trim(),
            note: _note.text.trim(),
          ),
        ),
        child: Text(l.concludeTitle),
      ),
    ];
  }
}
