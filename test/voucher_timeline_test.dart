import 'package:flutter_test/flutter_test.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/student_class_term.dart';
import 'package:chinese_tracker/models/voucher_timeline.dart';

AttendanceRecord visit(
  String sessionId,
  String date, {
  String? termId = 'T1',
  bool credited = false,
  bool booked = false,
  bool closed = false,
  String status = '',
  String? attendance,
  int start = 600,
}) =>
    AttendanceRecord(
      id: '${sessionId}_s1',
      sessionId: sessionId,
      studentId: 's1',
      teacherId: 't1',
      sessionDate: date,
      sessionTitle: 'HSK 2 $sessionId',
      startMinutes: start,
      endMinutes: start + 90,
      attended: credited,
      joinedBy: 'student',
      classTermId: termId,
      sessionCredited: credited,
      booked: booked,
      closed: closed,
      status: status,
      attendanceStatus: attendance,
    );

StudentClassTerm term(
  String id, {
  String status = 'active',
  int remaining = 8,
  int booked = 0,
  String start = '2026-11-01',
  String deadline = '2027-01-01',
}) =>
    StudentClassTerm(
      id: id,
      studentId: 's1',
      packageSize: 8,
      sessionsRemaining: remaining,
      sessionsUsed: 8 - remaining,
      status: status,
      startDate: start,
      deadlineDate: deadline,
      sessionsBooked: booked,
    );

void main() {
  group('VoucherEvent.build', () {
    test('ledger classes, legacy visits and bookings, newest first', () {
      final events = VoucherEvent.build(
        termId: 'T1',
        ledger: [
          VoucherLedgerEntry(
              id: 'inv_purchase',
              kind: 'purchase',
              termId: 'T1',
              sessions: 8,
              date: DateTime(2026, 11, 1, 9)),
          const VoucherLedgerEntry(
              id: 'a_s1',
              kind: 'session',
              termId: 'T1',
              sessionId: 'a',
              sessionDate: '2026-11-10',
              status: 'hadir',
              sessions: -1),
          const VoucherLedgerEntry(
              id: 'b_s1',
              kind: 'session',
              termId: 'T1',
              sessionId: 'b',
              sessionDate: '2026-11-12',
              status: 'hadir',
              removed: true,
              removedReason: 'wrong student',
              removedByName: 'Admin'),
          // Another voucher's class is not shown.
          const VoucherLedgerEntry(
              id: 'z_s1',
              kind: 'session',
              termId: 'T2',
              sessionId: 'z',
              sessionDate: '2026-11-13',
              sessions: -1),
        ],
        visits: [
          visit('a', '2026-11-10', credited: true, closed: true),
          // Charged before the ledger: no entry.
          visit('old', '2026-11-05', credited: true, closed: true, attendance: 'alpa'),
          // Booked for later.
          visit('next', '2026-12-20', booked: true),
          // Cancelled booking and another voucher's visit are left out.
          visit('gone', '2026-12-21', booked: true, status: 'cancelled'),
          visit('other', '2026-11-06', termId: 'T2', credited: true),
        ],
      );
      expect(events.map((e) => e.sessionId.isEmpty ? e.kind.name : e.sessionId).toList(),
          ['next', 'b', 'a', 'old', 'purchase']);
      expect(events[0].kind, VoucherEventKind.booked);
      expect(events[1].removed, isTrue);
      expect(events[1].usedSession, isFalse);
      expect(events[1].canRemove, isFalse);
      expect(events[2].usedSession, isTrue);
      expect(events[2].title, 'HSK 2 a');
      expect(events[3].status, 'alpa');
      expect(events[3].usedSession, isTrue);
      expect(events[4].sessions, 8);
      expect(events[4].dateKey, '2026-11-01');
    });

    test('an excused class uses no session but can still be removed', () {
      final events = VoucherEvent.build(termId: 'T1', ledger: const [
        VoucherLedgerEntry(
            id: 'c_s1',
            kind: 'session',
            termId: 'T1',
            sessionId: 'c',
            sessionDate: '2026-11-20',
            status: 'izin'),
      ], visits: const []);
      expect(events.single.usedSession, isFalse);
      expect(events.single.canRemove, isTrue);
    });
  });

  group('voucher in use', () {
    const today = '2026-12-11';
    test('the active voucher ending first with a free session', () {
      final terms = [
        term('late', deadline: '2027-03-01'),
        term('soon', deadline: '2027-01-15'),
        term('full', deadline: '2026-12-31', remaining: 2, booked: 2),
        term('past', deadline: '2026-12-01'),
        term('used', status: 'depleted', remaining: 0, start: '2026-11-20', deadline: '2026-12-20'),
      ];
      expect(voucherInUseId(terms, today), 'soon');
      expect(vouchersInOrder(terms, today).map((t) => t.id).toList(),
          ['soon', 'full', 'late', 'used', 'past']);
    });

    test('none when every voucher is used up or past its deadline', () {
      expect(
          voucherInUseId([
            term('a', status: 'expired'),
            term('b', deadline: '2026-12-10'),
          ], today),
          isNull);
      expect(voucherInUseId(const [], today), isNull);
    });
  });
}
