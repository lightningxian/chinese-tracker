import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/class_term_errors.dart';
import '../../core/errors/conclude_errors.dart';
import '../../core/errors/session_errors.dart';
import '../../core/session/active_firebase.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/responsive_card_grid.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/timetable_service.dart';
import '../teaching/move_class_dialog.dart';
import '../teaching/session_life.dart';
import '../timetable/holidays_view.dart';
import 'class_calendar_view_model.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/first_load.dart';

/// Classes tab: one calendar for upcoming and past classes. Tap a day to see
/// its classes (open or concluded) and to create a class on that date.
class TeacherAttendanceTab extends StatefulWidget {
  const TeacherAttendanceTab({super.key});

  @override
  State<TeacherAttendanceTab> createState() => _TeacherAttendanceTabState();
}

class _TeacherAttendanceTabState extends State<TeacherAttendanceTab> {
  // Review 2026-12-09: the classes by day, the chosen day and the holidays
  // live in ClassCalendarViewModel (test/class_calendar_view_model_test.dart);
  // this State keeps the calendar widget and the cards.
  CalendarFormat _format = CalendarFormat.month;
  ClassCalendarViewModel? _vm;
  String _vmFor = '';

  /// One ViewModel per signed-in user (an admin sees every session).
  ClassCalendarViewModel _calendarFor(AppUser user) {
    final key = '${user.uid}|${user.isAdmin}';
    if (_vm == null || _vmFor != key) {
      _vm?.dispose();
      final firestore = context.read<FirestoreService>();
      _vmFor = key;
      _vm = ClassCalendarViewModel(
        // Build 7: the admin sees every session, the timetable's too.
        sessions: user.isAdmin
            ? firestore.watchAllClassSessions()
            : firestore.watchMyTeachingSessions(AppConstants.contentTeacherId(user)),
        // Owner 2026-11-23: Indonesian holidays and closed days.
        holidays: TimetableService().watchHolidays(),
        isAdmin: user.isAdmin,
      )..addListener(_onVm);
    }
    return _vm!;
  }

  void _onVm() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _vm
      ?..removeListener(_onVm)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final user = context.watch<AuthService>().appUser;
    if (user == null) return const SizedBox.shrink();
    final vm = _calendarFor(user);
    if (vm.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            friendlyError(vm.error),
            style: TextStyle(color: AppColors.error),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final selected = vm.selected;
    final concludedCount = vm.concludedCount;
    final dayHoliday = vm.selectedHoliday;
        return LayoutBuilder(
          builder: (context, constraints) {
            const padding = 16.0;
            final gridWidth = constraints.maxWidth - padding * 2;
            return ListView(
              padding: const EdgeInsets.fromLTRB(padding, 8, padding, 88),
              children: [
                // Build 7: the teacher's day lives on the Schedule screen.
                if (!user.isAdmin) ...[
                  AppCard(
                    onTap: () => context.push('/teacher/schedule'),
                    child: Row(
                      children: [
                        Icon(Icons.today_outlined, color: AppColors.teal),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.scheduleTitle,
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(l.scheduleEntryHint,
                                  style: TextStyle(
                                      color: AppColors.textSecondary, fontSize: 12)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                AppCard(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: TableCalendar<ClassSession>(
                    firstDay: DateTime.utc(2024, 1, 1),
                    lastDay: DateTime.utc(2030, 12, 31),
                    focusedDay: vm.focusedDay,
                    calendarFormat: _format,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    availableCalendarFormats: {
                      CalendarFormat.month: l.calendarFormatMonth,
                      CalendarFormat.week: l.calendarFormatWeek,
                    },
                    selectedDayPredicate: (day) => isSameDay(vm.selectedDay, day),
                    holidayPredicate: vm.isHoliday,
                    eventLoader: vm.classesOn,
                    onDaySelected: vm.select,
                    onFormatChanged: (f) => setState(() => _format = f),
                    onPageChanged: vm.focus,
                    headerStyle: const HeaderStyle(
                      titleCentered: true,
                      formatButtonShowsNext: false,
                    ),
                    // UX review 2026-12-09: the centre teaches at weekends,
                    // so Saturday and Sunday look like any other day (the
                    // package greys them by default); holidays stay red.
                    daysOfWeekStyle: DaysOfWeekStyle(
                      weekendStyle: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                      weekdayStyle: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                    calendarStyle: CalendarStyle(
                      weekendTextStyle:
                          TextStyle(color: AppColors.textPrimary),
                      defaultTextStyle:
                          TextStyle(color: AppColors.textPrimary),
                      todayDecoration: BoxDecoration(
                        color: AppColors.accentSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.accent),
                      ),
                      todayTextStyle: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      markersMaxCount: 3,
                      markerSize: 6,
                      holidayTextStyle: TextStyle(
                          color: AppColors.error, fontWeight: FontWeight.w700),
                      holidayDecoration: const BoxDecoration(shape: BoxShape.circle),
                    ),
                    calendarBuilders: CalendarBuilders(
                      // Open classes = teal dot, concluded = grey dot.
                      singleMarkerBuilder: (context, day, session) => Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: session.isConcluded
                              ? AppColors.textSecondary.withValues(alpha: 0.5)
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (dayHoliday != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(dayHoliday.closed ? Icons.event_busy : Icons.celebration_outlined,
                                  color: AppColors.error),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      dayHoliday.name.isEmpty
                                          ? holidayKindLabel(l, dayHoliday.kind)
                                          : dayHoliday.name,
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                  Text(
                                    [
                                      if (dayHoliday.name.isNotEmpty)
                                        holidayKindLabel(l, dayHoliday.kind),
                                      switch (dayHoliday.decision) {
                                        'closed' => l.holidayClosed,
                                        'open' => l.holidayOpen,
                                        _ => l.holidayUndecided,
                                      },
                                    ].join(' · '),
                                    style: TextStyle(
                                        fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (user.isAdmin)
                            Wrap(spacing: 8, children: [
                              if (!dayHoliday.closed)
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error),
                                  onPressed: () => confirmDayDecision(context,
                                      date: dayHoliday.date, close: true, name: dayHoliday.name),
                                  child: Text(l.dayCloseButton),
                                ),
                              if (dayHoliday.decision != 'open')
                                OutlinedButton(
                                  onPressed: () => confirmDayDecision(context,
                                      date: dayHoliday.date, close: false),
                                  child: Text(l.dayOpenButton),
                                ),
                            ]),
                        ],
                      ),
                    ),
                  )
                else if (vm.canCloseSelectedDay)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => confirmDayDecision(context,
                          date: ClassCalendarViewModel.dateKey(vm.selectedDay), close: true),
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: Text(l.holidaysCloseThisDay),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('EEEE, d MMM yyyy').format(vm.selectedDay),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            selected.isEmpty
                                ? l.calendarNoClasses
                                : l.teacherAttClassCount(selected.length) +
                                    (concludedCount > 0
                                        ? ' · ${l.teacherAttConcludedCount(concludedCount)}'
                                        : ''),
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => context.push(vm.newClassPath),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l.teacherAttNewClassThisDay),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (selected.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      l.teacherAttEmptyDayHint,
                      style: TextStyle(
                          color: AppColors.textSecondary, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ResponsiveCardGrid(
                    width: gridWidth,
                    minCardWidth: 340,
                    children: [
                      for (final session in selected)
                        TeacherClassCard(
                          key: ValueKey(session.id),
                          session: session,
                          historyMode: session.isConcluded,
                          // Owner 2026-11-24: tap a class to open its page.
                          compact: true,
                          onOpen: () => context.push(user.isAdmin
                              ? '/admin/session/${session.id}'
                              : '/teacher/session/${session.id}'),
                        ),
                    ],
                  ),
              ],
            );
          },
        );
  }
}

/// One class: compact on the calendar (tap → the class page), full on the
/// class page (actions, add a student, the students).
class TeacherClassCard extends StatefulWidget {
  const TeacherClassCard({
    super.key,
    required this.session,
    required this.historyMode,
    this.compact = false,
    this.onOpen,
    this.listStudents = false,
  });

  final ClassSession session;
  final bool historyMode;
  final bool compact;

  /// Owner 2026-12-16: the class page shows the students as a list (with
  /// how long each one stayed); the busy calendar keeps the chips.
  final bool listStudents;
  final VoidCallback? onOpen;

  @override
  State<TeacherClassCard> createState() => TeacherClassCardState();
}

class TeacherClassCardState extends State<TeacherClassCard> {
  bool _deleting = false;
  final Set<String> _busyStudentIds = {};

  ClassSession get session => widget.session;
  bool get historyMode => widget.historyMode;

  /// Owner 2026-12-16: how long a student stayed (a record only; the
  /// voucher still uses one session for the class).
  Future<void> _pickStay(AttendanceRecord record, String name) async {
    final l = context.l10n;
    final full = session.endMinutes > session.startMinutes
        ? session.endMinutes - session.startMinutes
        : record.classMinutes;
    final choices = stayChoices(full);
    final current = record.minutesAttended ?? full;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.stayDialogTitle(name)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(l.stayDialogHelp,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ),
          for (final m in choices.reversed)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(m),
              child: Row(
                children: [
                  Icon(
                    m == current ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 20,
                    color: m == current ? AppColors.teal : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Text(m == full ? l.stayWholeClass(stayLabel(m)) : stayLabel(m)),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null || picked == current || !mounted) return;
    try {
      await context
          .read<FirestoreService>()
          .setMinutesAttended(record.id, picked >= full ? null : picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.staySaved(name, stayLabel(picked)))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _addStudent(AppUser student) async {
    if (_busyStudentIds.contains(student.uid)) return;
    final l = context.l10n;

    setState(() => _busyStudentIds.add(student.uid));
    try {
      await context.read<FirestoreService>().addStudentToSession(
            session: session,
            studentId: student.uid,
            studentName: student.name,
            studentNameChinese: student.displayNameChinese,
          );
      if (mounted) {
        // The list is a dialog on the root navigator (showDialog's default);
        // a plain pop here closed the class page instead (found 2026-12-15).
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.teacherAttStudentAdded(student.staffLabel)),
          ),
        );
      }
    } on SessionFullException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyError(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage(e, studentName: student.staffLabel)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyStudentIds.remove(student.uid));
    }
  }

  Future<void> _confirmRemoveStudent(
    AttendanceRecord record,
    String name,
  ) async {
    final l = context.l10n;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.teacherAttRemoveStudentTitle),
        content: Text(
          record.booked
              ? l.teacherAttRemoveBookedBody(name, session.sessionTitle)
              : l.teacherAttRemoveStudentBody(name, session.sessionTitle),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.loginRemove),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _busyStudentIds.add(record.studentId));
    try {
      await context.read<FirestoreService>().removeStudentFromSession(
            sessionId: session.id,
            studentId: record.studentId,
            booked: record.booked,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.teacherAttStudentRemoved(name))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyStudentIds.remove(record.studentId));
      }
    }
  }

  Future<void> _showAddStudentDialog(
    List<AppUser> allStudents,
    Set<String> joinedIds,
  ) async {
    final l = context.l10n;
    final available =
        allStudents.where((s) => !joinedIds.contains(s.uid)).toList();

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.teacherAttAllStudentsInClass)),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.teacherAttAddStudent),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: available.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final student = available[index];
              final busy = _busyStudentIds.contains(student.uid);

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                  child: Text(
                    student.name.isNotEmpty
                        ? student.name[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: AppColors.teal,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: Text(student.staffLabel),
                subtitle: student.email.isNotEmpty
                    ? Text(
                        student.email,
                        style: const TextStyle(fontSize: 12),
                      )
                    : null,
                trailing: busy
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                onTap: busy ? null : () => _addStudent(student),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.teacherAttClose),
          ),
        ],
      ),
    );
  }

  static const _maxSeats = 200;

  /// Owner 2026-12-15: any number of seats, never fewer than the students
  /// already in the class.
  Future<void> _editSeats(int inClass) async {
    final l = context.l10n;
    final min = inClass < 1 ? 1 : inClass;
    final controller = TextEditingController(text: '${session.capacity}');
    final formKey = GlobalKey<FormState>();
    final seats = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.classSeatsTitle),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              helperText: l.classSeatsHelper(min, _maxSeats),
              helperMaxLines: 2,
            ),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              return n == null || n < min || n > _maxSeats
                  ? l.classSeatsInvalid(min, _maxSeats)
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.maybePop(ctx),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, int.parse(controller.text.trim()));
              }
            },
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (seats == null || !mounted || seats == session.capacity) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<FirestoreService>().setSessionCapacity(session.id, seats);
      messenger.showSnackBar(SnackBar(content: Text(l.classSeatsSaved(seats))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(friendlyError(e)),
        backgroundColor: AppColors.error,
      ));
    }
  }

  Future<void> _confirmDelete() async {
    final l = context.l10n;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.teacherAttDeleteClassTitle),
        content: Text(l.teacherAttDeleteClassBody(session.sessionTitle)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.teacherAttDelete),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await context.read<FirestoreService>().deleteClassSession(session.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.teacherAttClassDeleted)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  String _errorMessage(Object e, {String? studentName}) {
    final l = context.l10n;
    if (refusedInPreview(e)) return l.previewNotAllowed;
    if (e is ClassConcludeException) {
      return e.message;
    }
    if (e is NoClassCreditsException) {
      final who = studentName ?? l.teacherAttThisStudent;
      return l.teacherAttNoCreditsFor(who);
    }
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') {
        return l.teacherAttDeletePermissionDenied;
      }
      return e.message ?? l.teacherAttDeleteFailed(e.code);
    }
    return friendlyError(e);
  }

  StatusPill _statusPill(bool concluded) {
    if (concluded) return StatusPills.concluded();
    if (session.isOpen) return StatusPills.open();
    return StatusPills.closed();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final firestore = context.read<FirestoreService>();
    final date = DateTime.tryParse(session.sessionDate);
    final dateLabel = date != null
        ? DateFormat('EEE, d MMM yyyy').format(date)
        : session.sessionDate;
    final concluded = session.isConcluded || historyMode;
    final busy = _deleting;
    final me = context.watch<AuthService>().appUser;
    final isAdmin = me?.isAdmin ?? false;

    return Stack(
      children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          onTap: widget.compact ? widget.onOpen : null,
          child: StreamBuilder<List<AppUser>>(
            stream: firestore.watchAllStudents(),
            builder: (context, studentsSnap) {
              final studentsById = <String, AppUser>{
                for (final s in studentsSnap.data ?? const <AppUser>[]) s.uid: s,
              };

              return StreamBuilder<List<AttendanceRecord>>(
                stream: firestore.watchSessionAttendance(session.id),
                builder: (context, attendanceSnap) {
                  final records = (attendanceSnap.data ?? [])
                      .where((r) => r.inClass)
                      .toList();
                  final stats = ClassCardStats.of(session, records);
                  final joined = stats.joined;
                  final joinedIds = stats.joinedIds;
                  final allStudents = studentsSnap.data ?? [];
                  final isFull = stats.isFull;
                  final pendingCharge = stats.pendingCharge;
                  final chargedCount = stats.charged;

                  final statsLine = concluded
                      ? l.teacherAttStatsConcluded(joined, chargedCount)
                      : l.teacherAttStatsOpen(
                          joined,
                          session.capacity,
                          pendingCharge,
                        );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.teal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.event_outlined,
                              size: 18,
                              color: AppColors.teal,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.sessionTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$dateLabel · ${session.timeRangeLabel}',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  statsLine,
                                  style: TextStyle(
                                    color: concluded
                                        ? AppColors.navy
                                        : session.isOpen
                                            ? AppColors.success
                                            : AppColors.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SessionStatusChips(
                                    session: session,
                                    quietWhenScheduled: true),
                                if (concluded && session.concludedAt != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      l.teacherAttConcludedAt(
                                        DateFormat('d MMM yyyy, HH:mm')
                                            .format(session.concludedAt!),
                                      ),
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _statusPill(concluded),
                          // The full card has the button with its words.
                          if (widget.compact &&
                              isAdmin &&
                              !concluded &&
                              canMoveClass(session))
                            IconButton(
                              onPressed: () =>
                                  showMoveClassDialog(context, session),
                              tooltip: l.moveClassTitle,
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.edit_calendar_outlined,
                                  size: 20, color: AppColors.teal),
                            ),
                        ],
                      ),
                      if (widget.compact) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                [
                                  if ((session.room ?? '').isNotEmpty) session.room!,
                                  if (session.teachersLabel.isNotEmpty) session.teachersLabel,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: AppColors.textSecondary, fontSize: 12),
                              ),
                            ),
                            Text(l.classOpenDetails,
                                style: TextStyle(
                                    color: AppColors.teal,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5)),
                            Icon(Icons.chevron_right, size: 18, color: AppColors.teal),
                          ],
                        ),
                      ] else ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SessionLifeActions(session: session),
                          // Owner 2026-12-15: the admin changes the seats of
                          // any class until it is closed.
                          if (!concluded &&
                              !session.isCancelled &&
                              isAdmin)
                            OutlinedButton.icon(
                              onPressed:
                                  busy ? null : () => _editSeats(joined),
                              icon: const Icon(Icons.event_seat_outlined,
                                  size: 16),
                              label: Text(l.classSeatsEdit(session.capacity)),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (canEditClass(session, me) && !concluded)
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => context.push(
                                        '/${isAdmin ? 'admin' : 'teacher'}/session/${session.id}/edit',
                                        extra: session,
                                      ),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: Text(l.teacherAttEdit),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (canEditClass(session, me) &&
                              !concluded &&
                              canDeleteClass(session, records))
                          OutlinedButton.icon(
                            onPressed: busy ? null : _confirmDelete,
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: Text(l.teacherAttDelete),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: BorderSide(color: AppColors.error),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!concluded)
                            TextButton.icon(
                              onPressed: busy || isFull
                                  ? null
                                  : () => _showAddStudentDialog(
                                        allStudents,
                                        joinedIds,
                                      ),
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 16,
                              ),
                              label: Text(
                                isFull ? l.commonFull : l.teacherAttAdd,
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (!concluded && isFull) ...[
                        const SizedBox(height: 6),
                        Text(
                          l.teacherAttAtCapacity,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      Text(
                        l.teacherAttStudentsCount(joined),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.navy,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (attendanceSnap.hasError)
                        Text(
                          attendanceSnap.error.toString(),
                          style: TextStyle(color: AppColors.error),
                        )
                      else if (attendanceSnap.firstLoad)
                        const LoadingBlock(height: 20)
                      else if (records.isEmpty)
                        Text(
                          l.teacherAttNoStudentsJoined,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        )
                      else if (widget.listStudents)
                        _studentList(records, studentsById, concluded, busy)
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: records.map((record) {
                            final student = studentsById[record.studentId];
                            final name = student?.staffLabel ??
                                (record.studentName?.isNotEmpty == true
                                    ? record.studentName!
                                    : l.commonStudent);
                            final removing =
                                _busyStudentIds.contains(record.studentId);
                            final status = record.sessionCredited
                                ? l.teacherAttChipCharged
                                : concluded
                                    ? l.teacherAttChipNotCharged
                                    : record.joinedByStudent
                                        ? l.attendanceJoined
                                        : l.teacherAttChipAdded;

                            if (removing) {
                              return const Chip(
                                label: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            }

                            // A Chip, not an InputChip: that one fades the
                            // names once the class is closed. The default
                            // overflow cut the Chinese characters.
                            final chip = Chip(
                              label: Text(
                                name,
                                overflow: TextOverflow.visible,
                                style: const TextStyle(fontSize: 12),
                              ),
                              avatar: Icon(
                                record.joinedByStudent
                                    ? Icons.person_outline
                                    : Icons.edit_note_outlined,
                                size: 16,
                                color: AppColors.teal,
                              ),
                              labelStyle: TextStyle(
                                color: record.sessionCredited
                                    ? AppColors.teal
                                    : concluded && !record.sessionCredited
                                        ? AppColors.error
                                        : AppColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onDeleted: concluded || busy
                                  ? null
                                  : () => _confirmRemoveStudent(record, name),
                            );
                            return Tooltip(message: status, child: chip);
                          }).toList(),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
        if (_deleting)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
          ),
      ],
    );
  }

  /// Owner 2026-12-16: one row per student: name, charged or not, how long
  /// they stayed (tap to change), and the remove button before the close.
  Widget _studentList(
    List<AttendanceRecord> records,
    Map<String, AppUser> studentsById,
    bool concluded,
    bool busy,
  ) {
    final l = context.l10n;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          for (var i = 0; i < records.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.border),
            Builder(builder: (context) {
              final record = records[i];
              final student = studentsById[record.studentId];
              final name = student?.staffLabel ??
                  (record.studentName?.isNotEmpty == true
                      ? record.studentName!
                      : l.commonStudent);
              final removing = _busyStudentIds.contains(record.studentId);
              final (status, statusColor) = record.sessionCredited
                  ? (l.teacherAttChipCharged, AppColors.teal)
                  : concluded
                      ? (l.teacherAttChipNotCharged, AppColors.error)
                      : record.joinedByStudent
                          ? (l.attendanceJoined, AppColors.textSecondary)
                          : (l.teacherAttChipAdded, AppColors.textSecondary);
              final full = session.endMinutes > session.startMinutes
                  ? session.endMinutes - session.startMinutes
                  : record.classMinutes;
              final stayed = record.minutesAttended ?? full;
              final short = record.minutesAttended != null && stayed < full;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: AppColors.chipGreenBg,
                      child: Text('${i + 1}',
                          style: TextStyle(fontSize: 12, color: AppColors.teal)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          Text(status, style: TextStyle(fontSize: 12, color: statusColor)),
                        ],
                      ),
                    ),
                    if (full > 0)
                      Tooltip(
                        message: l.stayTooltip,
                        child: OutlinedButton.icon(
                          onPressed: busy ? null : () => _pickStay(record, name),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: short ? AppColors.chipAmberFg : AppColors.textSecondary,
                            side: BorderSide(color: short ? AppColors.chipAmberFg : AppColors.border),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.schedule, size: 16),
                          label: Text(short
                              ? l.stayOfClass(stayLabel(stayed), stayLabel(full))
                              : stayLabel(stayed)),
                        ),
                      ),
                    if (removing)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    else if (!concluded)
                      IconButton(
                        tooltip: l.teacherAttRemoveStudentTitle,
                        onPressed: busy ? null : () => _confirmRemoveStudent(record, name),
                        icon: Icon(Icons.close, size: 18, color: AppColors.textSecondary),
                      )
                    else
                      const SizedBox(width: 8),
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
