import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/utils/load_errors.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../models/invoice.dart';
import '../../models/student_class_term.dart';
import '../../models/voucher_timeline.dart';
import '../../services/promotion_service.dart';
import '../../services/teaching_day_service.dart';

/// The class a voucher line points at (from `class_sessions`).
class VoucherClassInfo {
  const VoucherClassInfo({
    required this.title,
    required this.teachers,
    required this.startMinutes,
    required this.endMinutes,
    this.room = '',
  });

  final String title;
  final String teachers;
  final int startMinutes;
  final int endMinutes;
  final String room;
}

/// Someone else in that class.
class VoucherClassmate {
  const VoucherClassmate(this.name, this.status);

  final String name;

  /// `hadir`, `izin`, `alpa`, or `booked` (not closed yet).
  final String status;
}

/// Why the server refused a change (`reason` from `editVoucherHistory`).
class VoucherEditException implements Exception {
  const VoucherEditException(this.reason, [this.message = '']);
  final String reason;
  final String message;

  @override
  String toString() => message.isEmpty ? reason : message;
}

/// What the voucher page reads and writes (a fake in the test).
abstract class VoucherDetailSource {
  Stream<StudentClassTerm?> watchTerm(String termId);
  Stream<List<VoucherLedgerEntry>> watchLedger(String studentId);
  Stream<List<AttendanceRecord>> watchVisits(String studentId);
  Future<String> studentLabel(String studentId);
  Future<Invoice?> invoice(String invoiceId);
  Future<Map<String, VoucherClassInfo>> classes(List<String> sessionIds);
  Future<Map<String, List<VoucherClassmate>>> classmates(
      List<String> sessionIds, String studentId);
  Future<Map<String, String>> notes(List<String> sessionIds);

  /// The classes held on [dateKey] that were not cancelled.
  Future<List<ClassSession>> classesOn(String dateKey);
  Future<void> removeClass(
      {required String termId, required String sessionId, required String reason});
  Future<void> addClass({
    required String termId,
    required String sessionId,
    required String status,
    required String reason,
  });
}

/// Owner 2026-12-11: one voucher as a history the admin can correct.
class VoucherDetailViewModel extends ChangeNotifier {
  VoucherDetailViewModel({required this.termId, required VoucherDetailSource source})
      : _source = source;

  final String termId;
  final VoucherDetailSource _source;

  StudentClassTerm? term;
  bool loading = true;
  bool notFound = false;
  String? error;
  String studentLabel = '';
  Invoice? invoice;
  List<VoucherEvent> events = const [];
  final Map<String, VoucherClassInfo> classInfo = {};
  final Map<String, List<VoucherClassmate>> classmates = {};
  final Map<String, String> notes = {};

  /// Owner 2026-12-16: a shorter stay, by class (minutes stayed, class length).
  final Map<String, (int, int)> stays = {};

  List<VoucherLedgerEntry> _ledger = const [];
  List<AttendanceRecord> _visits = const [];
  final Set<String> _loaded = {};
  StreamSubscription<StudentClassTerm?>? _termSub;
  StreamSubscription<List<VoucherLedgerEntry>>? _ledgerSub;
  StreamSubscription<List<AttendanceRecord>>? _visitSub;
  String _studentId = '';
  bool _disposed = false;

  void start() {
    _termSub = _source.watchTerm(termId).listen((t) {
      term = t;
      notFound = t == null;
      if (t == null) {
        loading = false;
      } else if (_studentId != t.studentId) {
        _follow(t);
      }
      _notify();
    }, onError: _fail);
  }

  void _follow(StudentClassTerm t) {
    _studentId = t.studentId;
    _ledgerSub?.cancel();
    _visitSub?.cancel();
    _ledgerSub = _source.watchLedger(t.studentId).listen((l) {
      _ledger = l;
      _rebuild();
    }, onError: _fail);
    _visitSub = _source.watchVisits(t.studentId).listen((v) {
      _visits = v;
      _rebuild();
    }, onError: _fail);
    unawaited(_source.studentLabel(t.studentId).then((label) {
      studentLabel = label;
      _notify();
    }).catchError((Object _) {}));
    final inv = t.sourceInvoiceId ?? '';
    if (inv.isNotEmpty) {
      unawaited(_source.invoice(inv).then((i) {
        invoice = i;
        _notify();
      }).catchError((Object _) {}));
    }
  }

  void _rebuild() {
    events = VoucherEvent.build(termId: termId, ledger: _ledger, visits: _visits);
    stays
      ..clear()
      ..addAll({
        for (final v in _visits)
          if (v.leftEarly) v.sessionId: (v.minutesAttended!, v.classMinutes),
      });
    loading = false;
    _notify();
    unawaited(_loadDetails());
  }

  /// Class names, classmates and notes for the lines not read yet.
  Future<void> _loadDetails() async {
    final ids = [
      for (final e in events)
        if (e.isClass && e.sessionId.isNotEmpty && !_loaded.contains(e.sessionId)) e.sessionId,
    ];
    if (ids.isEmpty) return;
    _loaded.addAll(ids);
    try {
      final results = await Future.wait([
        _source.classes(ids),
        _source.classmates(ids, _studentId),
        _source.notes(ids),
      ]);
      classInfo.addAll(results[0] as Map<String, VoucherClassInfo>);
      classmates.addAll(results[1] as Map<String, List<VoucherClassmate>>);
      notes.addAll(results[2] as Map<String, String>);
      _notify();
    } catch (e) {
      _loaded.removeAll(ids);
      debugPrint('voucher details: $e');
    }
  }

  /// Null when done; otherwise the refusal reason.
  Future<String?> remove(VoucherEvent event, String reason) => _edit(event.sessionId,
      () => _source.removeClass(termId: termId, sessionId: event.sessionId, reason: reason));

  Future<String?> add(String sessionId, String status, String reason) => _edit(sessionId,
      () => _source.addClass(
          termId: termId, sessionId: sessionId, status: status, reason: reason));

  Future<String?> _edit(String sessionId, Future<void> Function() run) async {
    try {
      await run();
      // Classmates of that class changed: read them again.
      _loaded.remove(sessionId);
      classmates.remove(sessionId);
      unawaited(_loadDetails());
      return null;
    } on VoucherEditException catch (e) {
      return e.reason;
    } catch (e) {
      return friendlyError(e);
    }
  }

  Future<List<ClassSession>> classesOn(String dateKey) => _source.classesOn(dateKey);

  void _fail(Object e) {
    error = friendlyError(e);
    loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _termSub?.cancel();
    _ledgerSub?.cancel();
    _visitSub?.cancel();
    super.dispose();
  }
}

/// The live source: Firestore reads (admin) and the `editVoucherHistory` function.
class FirestoreVoucherDetailSource implements VoucherDetailSource {
  FirestoreVoucherDetailSource({FirebaseFirestore? db, FirebaseFunctions? functions})
      : _db = db ?? ActiveFirebase.firestore,
        _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  static List<List<String>> _chunks(List<String> ids) => [
        for (var i = 0; i < ids.length; i += 30)
          ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30),
      ];

  @override
  Stream<StudentClassTerm?> watchTerm(String termId) => _db
      .collection(AppConstants.studentClassTermsCollection)
      .doc(termId)
      .snapshots()
      .noticeErrors()
      .map((d) => d.exists ? StudentClassTerm.fromFirestore(d) : null);

  @override
  Stream<List<VoucherLedgerEntry>> watchLedger(String studentId) => _db
      .collection('voucher_history')
      .where('studentId', isEqualTo: studentId)
      .snapshots()
      .noticeErrors()
      .map((s) => s.docs.map(VoucherLedgerEntry.fromDoc).toList());

  @override
  Stream<List<AttendanceRecord>> watchVisits(String studentId) => _db
      .collection(AppConstants.attendanceCollection)
      .where('studentId', isEqualTo: studentId)
      .snapshots()
      .noticeErrors()
      .map((s) => s.docs.map(AttendanceRecord.fromFirestore).toList());

  @override
  Future<String> studentLabel(String studentId) async =>
      (await PromotionService().staffLabels([studentId]))[studentId] ?? '';

  @override
  Future<Invoice?> invoice(String invoiceId) async {
    final d = await _db.collection(AppConstants.invoicesCollection).doc(invoiceId).get();
    return d.exists ? Invoice.fromFirestore(d) : null;
  }

  @override
  Future<Map<String, VoucherClassInfo>> classes(List<String> sessionIds) async {
    final out = <String, VoucherClassInfo>{};
    for (final chunk in _chunks(sessionIds)) {
      final snap = await _db
          .collection(AppConstants.classSessionsCollection)
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final d in snap.docs) {
        final s = ClassSession.fromFirestore(d);
        out[d.id] = VoucherClassInfo(
          title: s.sessionTitle,
          teachers: s.teachersLabel,
          startMinutes: s.startMinutes,
          endMinutes: s.endMinutes,
          room: s.room ?? '',
        );
      }
    }
    return out;
  }

  @override
  Future<Map<String, List<VoucherClassmate>>> classmates(
      List<String> sessionIds, String studentId) async {
    final out = <String, List<VoucherClassmate>>{for (final id in sessionIds) id: []};
    for (final chunk in _chunks(sessionIds)) {
      final snap = await _db
          .collection(AppConstants.attendanceCollection)
          .where('sessionId', whereIn: chunk)
          .get();
      for (final d in snap.docs) {
        final a = AttendanceRecord.fromFirestore(d);
        if (a.studentId == studentId || a.status == 'cancelled') continue;
        if (!a.booked && !a.attended && !a.sessionCredited) continue;
        final cn = (a.studentNameChinese ?? '').trim();
        final latin = (a.studentName ?? '').trim();
        final name = cn.isEmpty
            ? latin
            : (latin.isEmpty ? cn : '$cn ($latin)');
        final status = a.closed || a.sessionCredited
            ? (a.normalizedStatus ?? AttendanceRecord.hadir)
            : 'booked';
        out[a.sessionId]?.add(VoucherClassmate(name.isEmpty ? a.studentId : name, status));
      }
    }
    for (final list in out.values) {
      list.sort((a, b) => a.name.compareTo(b.name));
    }
    return out;
  }

  /// Notes are extra: if they cannot be read, the history still shows.
  @override
  Future<Map<String, String>> notes(List<String> sessionIds) async {
    try {
      return await TeachingDayService(firestore: _db).sessionNotes(sessionIds);
    } catch (e) {
      debugPrint('session notes: $e');
      return const {};
    }
  }

  @override
  Future<List<ClassSession>> classesOn(String dateKey) async {
    final snap = await _db
        .collection(AppConstants.classSessionsCollection)
        .where('sessionDate', isEqualTo: dateKey)
        .get();
    return snap.docs.map(ClassSession.fromFirestore).where((s) => !s.isCancelled).toList()
      ..sort((a, b) => a.startMinutes - b.startMinutes);
  }

  Future<void> _call(Map<String, dynamic> data) async {
    try {
      await _functions.httpsCallable('editVoucherHistory').call<dynamic>(data);
    } on FirebaseFunctionsException catch (e) {
      final d = e.details;
      throw VoucherEditException(
          d is Map ? '${d['reason'] ?? e.code}' : e.code, e.message ?? e.code);
    }
  }

  @override
  Future<void> removeClass(
          {required String termId, required String sessionId, required String reason}) =>
      _call({'action': 'remove', 'termId': termId, 'sessionId': sessionId, 'reason': reason});

  @override
  Future<void> addClass({
    required String termId,
    required String sessionId,
    required String status,
    required String reason,
  }) =>
      _call({
        'action': 'add',
        'termId': termId,
        'sessionId': sessionId,
        'status': status,
        'reason': reason,
      });
}
