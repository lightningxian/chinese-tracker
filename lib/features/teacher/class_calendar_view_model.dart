import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../services/timetable_service.dart';

/// Review 2026-12-09: the state of the Classes calendar, moved out of
/// `TeacherAttendanceTab` (which keeps the calendar widget and the cards).
///
/// It listens to the classes (every session for an admin, the teacher's own
/// otherwise) and to the holidays, groups the classes by day (cancelled ones
/// leave the calendar, owner 2026-11-24), and keeps the chosen day.
class ClassCalendarViewModel extends ChangeNotifier {
  ClassCalendarViewModel({
    required Stream<List<ClassSession>> sessions,
    required Stream<Map<String, Holiday>> holidays,
    required this.isAdmin,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    selectedDay = _now();
    focusedDay = selectedDay;
    _sessionsSub = sessions.listen((list) {
      byDay = groupByDay(list);
      loading = false;
      error = null;
      _changed();
    }, onError: (Object e) {
      loading = false;
      error = e;
      _changed();
    });
    _holidaysSub = holidays.listen((h) {
      this.holidays = h;
      _changed();
    }, onError: (Object e) => debugPrint('calendar holidays: $e'));
  }

  final bool isAdmin;
  final DateTime Function() _now;
  late final StreamSubscription<List<ClassSession>> _sessionsSub;
  late final StreamSubscription<Map<String, Holiday>> _holidaysSub;
  bool _disposed = false;

  bool loading = true;
  Object? error;
  Map<DateTime, List<ClassSession>> byDay = const {};
  Map<String, Holiday> holidays = const {};
  late DateTime selectedDay;
  late DateTime focusedDay;

  static String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static DateTime dayKey(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// Classes by day, earliest start first; cancelled classes are left out.
  static Map<DateTime, List<ClassSession>> groupByDay(List<ClassSession> sessions) {
    final map = <DateTime, List<ClassSession>>{};
    for (final s in sessions) {
      if (s.isCancelled) continue;
      final parsed = DateTime.tryParse(s.sessionDate);
      if (parsed == null) continue;
      map.putIfAbsent(dayKey(parsed), () => []).add(s);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    }
    return map;
  }

  List<ClassSession> classesOn(DateTime day) => byDay[dayKey(day)] ?? const [];
  List<ClassSession> get selected => classesOn(selectedDay);
  int get concludedCount => selected.where((s) => s.isConcluded).length;
  bool isHoliday(DateTime day) => holidays.containsKey(dateKey(day));
  Holiday? get selectedHoliday => holidays[dateKey(selectedDay)];

  /// An admin may close the chosen day when it is not a holiday already
  /// and not in the past.
  bool get canCloseSelectedDay =>
      isAdmin &&
      selectedHoliday == null &&
      !selectedDay.isBefore(_now().subtract(const Duration(days: 1)));

  /// Where "New class on this day" goes.
  String get newClassPath =>
      '${isAdmin ? '/admin' : '/teacher'}/session/new?date=${dateKey(selectedDay)}';

  void select(DateTime day, DateTime focused) {
    selectedDay = day;
    focusedDay = focused;
    _changed();
  }

  /// Paging the calendar moves the focus without a rebuild.
  void focus(DateTime day) => focusedDay = day;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionsSub.cancel();
    _holidaysSub.cancel();
    super.dispose();
  }
}

/// Whether [user] may change [s] as a whole: a class that is not from the
/// timetable, by an admin or its own main teacher. A timetable class follows
/// its schedule, or moves with "Move class".
bool canEditClass(ClassSession s, AppUser? user) =>
    user != null &&
    !s.fromTimetable &&
    !s.isClosedOrCancelled &&
    (user.isAdmin || user.uid == s.teacherId);

/// A one-off class nobody has booked may be deleted. With bookings it is
/// cancelled instead, which gives the voucher sessions back.
bool canDeleteClass(ClassSession s, List<AttendanceRecord> records) =>
    !s.fromTimetable && s.bookedCount <= 0 && !records.any((r) => r.booked);

/// The numbers on one class card (review 2026-12-09, from `TeacherClassCard`).
@immutable
class ClassCardStats {
  const ClassCardStats({
    required this.joined,
    required this.joinedIds,
    required this.charged,
    required this.pendingCharge,
    required this.isFull,
  });

  /// [records] of the session; cancelled bookings do not count.
  factory ClassCardStats.of(ClassSession session, List<AttendanceRecord> records) {
    final inClass = records.where((r) => r.inClass).toList();
    final charged = inClass.where((r) => r.sessionCredited).length;
    return ClassCardStats(
      joined: inClass.length,
      joinedIds: {for (final r in inClass) r.studentId},
      charged: charged,
      pendingCharge: inClass.length - charged,
      isFull: inClass.length >= session.capacity,
    );
  }

  final int joined;
  final Set<String> joinedIds;
  final int charged;
  final int pendingCharge;
  final bool isFull;
}
