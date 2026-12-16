import 'package:chinese_tracker/features/teaching/admin_live_classes_page.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/class_session.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:flutter_test/flutter_test.dart';

AttendanceRecord _visit({int? minutes}) => AttendanceRecord(
      id: 's_u',
      sessionId: 's',
      studentId: 'u',
      teacherId: 't',
      sessionDate: '2026-12-15',
      sessionTitle: 'Tuesday Class',
      startMinutes: 16 * 60,
      endMinutes: 18 * 60,
      attended: true,
      joinedBy: 'student',
      minutesAttended: minutes,
    );

ClassSession _session(String id, DateTime day, int start, int end, {String status = ''}) =>
    ClassSession(
      id: id,
      teacherId: 't',
      sessionDate: FirestoreService.sessionDateKey(day),
      sessionTitle: id,
      startMinutes: start,
      endMinutes: end,
      capacity: 8,
      isOpen: true,
      status: status,
    );

void main() {
  test('owner 2026-12-16: stay labels and choices', () {
    expect(stayLabel(60), '1 h');
    expect(stayLabel(90), '1.5 h');
    expect(stayLabel(120), '2 h');
    expect(stayLabel(45), '45 min');
    expect(stayChoices(120), [30, 60, 90, 120]);
    expect(stayChoices(0).last, 240);
  });

  test('a shorter stay is only a record: no stay = the whole class', () {
    expect(_visit().stayedMinutes, 120);
    expect(_visit().leftEarly, isFalse);
    expect(_visit(minutes: 60).stayedMinutes, 60);
    expect(_visit(minutes: 60).leftEarly, isTrue);
    expect(_visit(minutes: 60).sessionCredited, isFalse,
        reason: 'the stay never touches the voucher fields');
  });

  test('Class page: running now, later today, to conclude (oldest first)', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final mins = now.hour * 60 + now.minute;
    final yesterday = today.subtract(const Duration(days: 1));
    final sessions = [
      _session('done', yesterday, 600, 660, status: 'done'),
      _session('old', yesterday, 600, 660),
      _session('older', today.subtract(const Duration(days: 2)), 600, 660),
      if (mins >= 10 && mins <= 24 * 60 - 10) _session('now', today, mins - 5, mins + 5),
      if (mins <= 24 * 60 - 70) _session('later', today, mins + 30, mins + 60),
      _session('cancelled', yesterday, 600, 660, status: 'cancelled'),
    ];
    final g = LiveClassGroups.of(sessions, FirestoreService.sessionDateKey(today));
    expect(g.toConclude.map((s) => s.id), ['older', 'old']);
    if (mins >= 10 && mins <= 24 * 60 - 10) expect(g.now.map((s) => s.id), ['now']);
    if (mins <= 24 * 60 - 70) expect(g.later.map((s) => s.id), ['later']);
  });
}
