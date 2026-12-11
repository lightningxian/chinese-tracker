import 'package:cloud_firestore/cloud_firestore.dart';

import 'attendance_record.dart';
import 'student_class_term.dart';

/// Owner 2026-12-11: what happened on one voucher, newest first: bought,
/// each class it paid for (or would have, before an admin removed it), the
/// classes booked on it, and the expiry. Built from the `voucher_history`
/// ledger plus the student's attendance records (classes charged before the
/// ledger existed and coming bookings have no ledger entry).
enum VoucherEventKind { purchase, classTaken, booked, expiry }

/// One `voucher_history` document.
class VoucherLedgerEntry {
  const VoucherLedgerEntry({
    required this.id,
    required this.kind,
    required this.termId,
    this.sessionId = '',
    this.sessionDate = '',
    this.status = '',
    this.sessions = 0,
    this.date,
    this.removed = false,
    this.removedReason = '',
    this.removedByName = '',
    this.addedByAdmin = false,
    this.addedReason = '',
    this.addedByName = '',
  });

  final String id;
  final String kind;
  final String termId;
  final String sessionId;
  final String sessionDate;
  final String status;

  /// Sessions added (+, a purchase) or used (−).
  final int sessions;
  final DateTime? date;
  final bool removed;
  final String removedReason;
  final String removedByName;
  final bool addedByAdmin;
  final String addedReason;
  final String addedByName;

  factory VoucherLedgerEntry.fromMap(String id, Map<String, dynamic> m) =>
      VoucherLedgerEntry(
        id: id,
        kind: m['kind'] as String? ?? '',
        termId: m['termId'] as String? ?? '',
        sessionId: m['sessionId'] as String? ?? '',
        sessionDate: m['sessionDate'] as String? ?? '',
        status: m['status'] as String? ?? '',
        sessions: (m['sessions'] as num?)?.toInt() ?? 0,
        date: (m['date'] as Timestamp?)?.toDate(),
        removed: m['removed'] == true,
        removedReason: m['removedReason'] as String? ?? '',
        removedByName: m['removedByName'] as String? ?? '',
        addedByAdmin: m['addedByAdmin'] == true,
        addedReason: m['addedReason'] as String? ?? '',
        addedByName: m['addedByName'] as String? ?? '',
      );

  factory VoucherLedgerEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      VoucherLedgerEntry.fromMap(d.id, d.data() ?? const {});
}

/// A line of the voucher's history.
class VoucherEvent {
  const VoucherEvent({
    required this.kind,
    required this.dateKey,
    this.sessionId = '',
    this.status = '',
    this.sessions = 0,
    this.when,
    this.removed = false,
    this.removedReason = '',
    this.removedByName = '',
    this.addedByAdmin = false,
    this.addedReason = '',
    this.addedByName = '',
    this.title = '',
    this.startMinutes = 0,
    this.endMinutes = 0,
  });

  final VoucherEventKind kind;

  /// `yyyy-MM-dd`: the class date, or the day of a purchase or expiry.
  final String dateKey;
  final String sessionId;

  /// `hadir`, `izin`, `alpa` (classes), "" otherwise.
  final String status;
  final int sessions;
  final DateTime? when;
  final bool removed;
  final String removedReason;
  final String removedByName;
  final bool addedByAdmin;
  final String addedReason;
  final String addedByName;

  /// From the attendance record when there is one (the class page has more).
  final String title;
  final int startMinutes;
  final int endMinutes;

  bool get isClass =>
      kind == VoucherEventKind.classTaken || kind == VoucherEventKind.booked;

  /// A class that used a session and was not removed.
  bool get usedSession => kind == VoucherEventKind.classTaken && sessions < 0 && !removed;

  /// Only taken classes are removed here (a booking is cancelled on the class page).
  bool get canRemove => kind == VoucherEventKind.classTaken && !removed;

  /// The newest classes first; on one day the later class first.
  static List<VoucherEvent> build({
    required String termId,
    required List<VoucherLedgerEntry> ledger,
    required List<AttendanceRecord> visits,
  }) {
    final events = <VoucherEvent>[];
    final ledgerSessions = <String>{};
    final visitBySession = {for (final v in visits) v.sessionId: v};
    String dayOf(DateTime? d) => d == null
        ? ''
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';

    for (final e in ledger) {
      if (e.termId != termId) continue;
      switch (e.kind) {
        case 'purchase':
          events.add(VoucherEvent(
              kind: VoucherEventKind.purchase,
              dateKey: dayOf(e.date),
              sessions: e.sessions,
              when: e.date));
        case 'expiry':
          events.add(VoucherEvent(
              kind: VoucherEventKind.expiry,
              dateKey: dayOf(e.date),
              sessions: e.sessions,
              when: e.date));
        case 'session':
          if (e.sessionId.isEmpty) continue;
          ledgerSessions.add(e.sessionId);
          final v = visitBySession[e.sessionId];
          events.add(VoucherEvent(
            kind: VoucherEventKind.classTaken,
            dateKey: e.sessionDate.isNotEmpty ? e.sessionDate : (v?.sessionDate ?? ''),
            sessionId: e.sessionId,
            status: e.status,
            sessions: e.sessions,
            when: e.date,
            removed: e.removed,
            removedReason: e.removedReason,
            removedByName: e.removedByName,
            addedByAdmin: e.addedByAdmin,
            addedReason: e.addedReason,
            addedByName: e.addedByName,
            title: v?.sessionTitle ?? '',
            startMinutes: v?.startMinutes ?? 0,
            endMinutes: v?.endMinutes ?? 0,
          ));
      }
    }

    for (final v in visits) {
      if (v.classTermId != termId || ledgerSessions.contains(v.sessionId)) continue;
      if (v.status == 'cancelled') continue;
      if (v.sessionCredited) {
        // Charged before the ledger existed (Build 7).
        events.add(VoucherEvent(
          kind: VoucherEventKind.classTaken,
          dateKey: v.sessionDate,
          sessionId: v.sessionId,
          status: v.normalizedStatus ?? AttendanceRecord.hadir,
          sessions: -1,
          title: v.sessionTitle,
          startMinutes: v.startMinutes,
          endMinutes: v.endMinutes,
        ));
      } else if (v.booked && !v.closed) {
        events.add(VoucherEvent(
          kind: VoucherEventKind.booked,
          dateKey: v.sessionDate,
          sessionId: v.sessionId,
          title: v.sessionTitle,
          startMinutes: v.startMinutes,
          endMinutes: v.endMinutes,
        ));
      }
    }

    int rank(VoucherEvent e) => switch (e.kind) {
          VoucherEventKind.expiry => 3,
          VoucherEventKind.booked => 2,
          VoucherEventKind.classTaken => 1,
          VoucherEventKind.purchase => 0,
        };
    events.sort((a, b) {
      final byDate = b.dateKey.compareTo(a.dateKey);
      if (byDate != 0) return byDate;
      final byKind = rank(b) - rank(a);
      if (byKind != 0) return byKind;
      return b.startMinutes - a.startMinutes;
    });
    return events;
  }
}

/// Owner 2026-12-11: which voucher the next class is taken from, the same
/// rule as the server's `termForBooking`: an active voucher, not past its
/// deadline, with a free session; the one ending first. Null when none.
String? voucherInUseId(List<StudentClassTerm> terms, String today) {
  final usable = terms
      .where((t) => t.status == StudentClassTerm.statusActive)
      .where((t) => t.deadlineDate.isEmpty || t.deadlineDate.compareTo(today) >= 0)
      .where((t) => t.sessionsRemaining - t.sessionsBooked > 0)
      .toList()
    ..sort((a, b) => (a.deadlineDate.isEmpty ? '9' : a.deadlineDate)
        .compareTo(b.deadlineDate.isEmpty ? '9' : b.deadlineDate));
  return usable.isEmpty ? null : usable.first.id;
}

/// The vouchers in the order the admin reads them: the one in use, the ones
/// waiting their turn (soonest deadline first), then used-up and expired
/// ones (newest first).
List<StudentClassTerm> vouchersInOrder(List<StudentClassTerm> terms, String today) {
  final inUse = voucherInUseId(terms, today);
  bool waiting(StudentClassTerm t) =>
      t.id != inUse &&
      t.status == StudentClassTerm.statusActive &&
      t.sessionsRemaining > 0 &&
      (t.deadlineDate.isEmpty || t.deadlineDate.compareTo(today) >= 0);
  int group(StudentClassTerm t) => t.id == inUse ? 0 : (waiting(t) ? 1 : 2);
  return [...terms]..sort((a, b) {
      final g = group(a) - group(b);
      if (g != 0) return g;
      if (group(a) == 1) return a.deadlineDate.compareTo(b.deadlineDate);
      return b.startDate.compareTo(a.startDate);
    });
}
