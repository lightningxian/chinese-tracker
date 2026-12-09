// Review 2026-12-09: the Classes calendar rules, tested without Firebase
// through ClassCalendarViewModel (fed by stream controllers) and
// ClassCardStats.
import 'dart:async';

import 'package:chinese_tracker/features/teacher/class_calendar_view_model.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/class_session.dart';
import 'package:chinese_tracker/services/timetable_service.dart';
import 'package:flutter_test/flutter_test.dart';

ClassSession _session(String id, String date, int start,
        {String status = '', bool concluded = false, int capacity = 8}) =>
    ClassSession(
      id: id,
      teacherId: 't1',
      sessionDate: date,
      sessionTitle: id,
      startMinutes: start,
      endMinutes: start + 90,
      capacity: capacity,
      isOpen: true,
      isConcluded: concluded,
      status: status,
    );

AttendanceRecord _att(String student,
        {bool booked = true, bool credited = false, String status = ''}) =>
    AttendanceRecord(
      id: 's_$student',
      sessionId: 's',
      studentId: student,
      teacherId: 't1',
      sessionDate: '2026-12-10',
      sessionTitle: 's',
      startMinutes: 600,
      endMinutes: 690,
      attended: false,
      joinedBy: 'student',
      booked: booked,
      sessionCredited: credited,
      status: status,
    );

void main() {
  final now = DateTime(2026, 12, 10, 9);
  late StreamController<List<ClassSession>> sessions;
  late StreamController<Map<String, Holiday>> holidays;
  ClassCalendarViewModel vm({bool admin = false}) => ClassCalendarViewModel(
        sessions: sessions.stream,
        holidays: holidays.stream,
        isAdmin: admin,
        now: () => now,
      );
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    sessions = StreamController.broadcast();
    holidays = StreamController.broadcast();
  });

  test('waits for the classes, then groups them by day, earliest first; cancelled ones leave', () async {
    final m = vm();
    expect(m.loading, isTrue);
    sessions.add([
      _session('late', '2026-12-10', 900),
      _session('early', '2026-12-10', 480, concluded: true),
      _session('gone', '2026-12-10', 600, status: 'cancelled'),
      _session('next', '2026-12-11', 600),
      _session('bad', 'not a date', 600),
    ]);
    await settle();
    expect(m.loading, isFalse);
    expect(m.selected.map((s) => s.id), ['early', 'late']);
    expect(m.concludedCount, 1);
    expect(m.classesOn(DateTime(2026, 12, 11)).single.id, 'next');
    expect(m.byDay.length, 2);
    m.dispose();
  });

  test('choosing a day moves the selection and the new-class link', () async {
    final m = vm();
    sessions.add([_session('next', '2026-12-11', 600)]);
    await settle();
    expect(m.newClassPath, '/teacher/session/new?date=2026-12-10');
    var notified = 0;
    m.addListener(() => notified++);
    m.select(DateTime(2026, 12, 11), DateTime(2026, 12, 11));
    expect(notified, 1);
    expect(m.selected.single.id, 'next');
    expect(m.newClassPath, '/teacher/session/new?date=2026-12-11');
    m.focus(DateTime(2027, 1, 1));
    expect(notified, 1, reason: 'paging the calendar does not rebuild');
    m.dispose();
  });

  test('holidays: marked on the calendar; an admin may close a coming day only', () async {
    final m = vm(admin: true);
    sessions.add(const []);
    holidays.add({
      '2026-12-25': const Holiday(
          date: '2026-12-25', name: 'Natal', kind: 'national', decision: ''),
    });
    await settle();
    expect(m.isHoliday(DateTime(2026, 12, 25)), isTrue);
    expect(m.isHoliday(DateTime(2026, 12, 24)), isFalse);
    expect(m.canCloseSelectedDay, isTrue, reason: 'today, no holiday');
    expect(m.newClassPath, startsWith('/admin/'));

    m.select(DateTime(2026, 12, 25), DateTime(2026, 12, 25));
    expect(m.selectedHoliday?.name, 'Natal');
    expect(m.canCloseSelectedDay, isFalse, reason: 'already a holiday');

    m.select(DateTime(2026, 12, 1), DateTime(2026, 12, 1));
    expect(m.canCloseSelectedDay, isFalse, reason: 'in the past');
    m.dispose();

    final teacher = vm();
    expect(teacher.canCloseSelectedDay, isFalse, reason: 'teachers never close days');
    teacher.dispose();
  });

  test('a failed class list is shown as an error, not as an empty calendar', () async {
    final m = vm();
    sessions.addError(StateError('permission-denied'));
    await settle();
    expect(m.loading, isFalse);
    expect(m.error, isA<StateError>());
    m.dispose();
  });

  test('card numbers: cancelled bookings do not count; charged and waiting; full', () {
    final session = _session('s', '2026-12-10', 600, capacity: 3);
    final stats = ClassCardStats.of(session, [
      _att('a', credited: true),
      _att('b'),
      _att('c', status: 'cancelled'),
      _att('d', booked: false),
    ]);
    expect(stats.joined, 2);
    expect(stats.joinedIds, {'a', 'b'});
    expect(stats.charged, 1);
    expect(stats.pendingCharge, 1);
    expect(stats.isFull, isFalse);
    expect(ClassCardStats.of(session, [_att('a'), _att('b'), _att('e')]).isFull, isTrue);
  });
}
