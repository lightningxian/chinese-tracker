import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/refresh/app_refresh.dart';
import '../../core/session/active_firebase.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/student_class_term.dart';
import '../../models/term_sheet.dart';
import '../../models/voucher_timeline.dart';

/// What the Term sheet reads. Every query is bounded: the active vouchers,
/// the vouchers whose deadline is recent or ahead, and the history, visits
/// and students of those vouchers only (`in` queries of 30).
abstract class TermSheetSource {
  Future<List<StudentClassTerm>> loadVouchers({required String sinceKey});
  Future<List<VoucherLedgerEntry>> loadLedger(List<String> termIds);
  Future<List<AttendanceRecord>> loadVisits(List<String> termIds);
  Future<Map<String, AppUser>> loadStudents(List<String> studentIds);
  Future<void> setPriceNote(String termId, String note);
}

class FirestoreTermSheetSource implements TermSheetSource {
  FirestoreTermSheetSource([FirebaseFirestore? db])
      : _db = db ?? ActiveFirebase.firestore;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _terms =>
      _db.collection(AppConstants.studentClassTermsCollection);

  static Iterable<List<String>> _chunks(List<String> ids) sync* {
    for (var i = 0; i < ids.length; i += 30) {
      yield ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
    }
  }

  @override
  Future<List<StudentClassTerm>> loadVouchers(
      {required String sinceKey}) async {
    final results = await Future.wait([
      _terms.where('status', isEqualTo: StudentClassTerm.statusActive).get(),
      // Finished lately: their deadline is recent (or still ahead).
      _terms.where('deadlineDate', isGreaterThanOrEqualTo: sinceKey).get(),
    ]);
    final byId = <String, StudentClassTerm>{};
    for (final snap in results) {
      for (final d in snap.docs) {
        byId[d.id] = StudentClassTerm.fromFirestore(d);
      }
    }
    return byId.values.toList();
  }

  @override
  Future<List<VoucherLedgerEntry>> loadLedger(List<String> termIds) async {
    final snaps = await Future.wait([
      for (final c in _chunks(termIds))
        _db.collection('voucher_history').where('termId', whereIn: c).get(),
    ]);
    return [for (final s in snaps) ...s.docs.map(VoucherLedgerEntry.fromDoc)];
  }

  @override
  Future<List<AttendanceRecord>> loadVisits(List<String> termIds) async {
    final snaps = await Future.wait([
      for (final c in _chunks(termIds))
        _db
            .collection(AppConstants.attendanceCollection)
            .where('classTermId', whereIn: c)
            .get(),
    ]);
    return [
      for (final s in snaps) ...s.docs.map(AttendanceRecord.fromFirestore)
    ];
  }

  @override
  Future<Map<String, AppUser>> loadStudents(List<String> studentIds) async {
    final snaps = await Future.wait([
      for (final c in _chunks(studentIds))
        _db
            .collection(AppConstants.usersCollection)
            .where(FieldPath.documentId, whereIn: c)
            .get(),
    ]);
    return {
      for (final s in snaps)
        for (final d in s.docs) d.id: AppUser.fromFirestore(d),
    };
  }

  @override
  Future<void> setPriceNote(String termId, String note) =>
      _terms.doc(termId).update({
        'priceNote': note.trim().isEmpty ? FieldValue.delete() : note.trim(),
      });
}

/// Owner 2026-12-16: the paper "DAFTAR TERM MURID" sheet, filled from the
/// vouchers and their class history. Read once; the top-bar Refresh reads again.
class TermSheetViewModel extends ChangeNotifier {
  TermSheetViewModel(this._source, {DateTime Function()? now})
      : _now = now ?? DateTime.now {
    AppRefresh.tick.addListener(load);
  }

  final TermSheetSource _source;
  final DateTime Function() _now;

  static const finishedDays = 30;

  bool loading = true;
  Object? error;
  bool withFinished = true;
  List<TermSheetRow> _rows = const [];
  List<TermSheetGroup> groups = const [];
  bool _disposed = false;
  int _run = 0;

  String get todayKey => _key(_now());

  static String _key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    final run = ++_run;
    loading = true;
    error = null;
    _notify();
    try {
      final since = _key(_now().subtract(const Duration(days: finishedDays)));
      final vouchers = await _source.loadVouchers(sinceKey: since);
      final ids = [for (final v in vouchers) v.id];
      final studentIds = {for (final v in vouchers) v.studentId}
          .where((s) => s.isNotEmpty)
          .toList();
      final results = await Future.wait([
        _source.loadLedger(ids),
        _source.loadVisits(ids),
        _source.loadStudents(studentIds),
      ]);
      if (run != _run) return;
      final ledger = results[0] as List<VoucherLedgerEntry>;
      final visits = results[1] as List<AttendanceRecord>;
      final students = results[2] as Map<String, AppUser>;
      final ledgerByTerm = <String, List<VoucherLedgerEntry>>{};
      for (final e in ledger) {
        ledgerByTerm.putIfAbsent(e.termId, () => []).add(e);
      }
      final visitsByTerm = <String, List<AttendanceRecord>>{};
      for (final v in visits) {
        final t = v.classTermId;
        if (t == null || t.isEmpty) continue;
        visitsByTerm.putIfAbsent(t, () => []).add(v);
      }
      _rows = [
        for (final v in vouchers)
          TermSheetRow.build(
            term: v,
            ledger: ledgerByTerm[v.id] ?? const [],
            visits: visitsByTerm[v.id] ?? const [],
            student: students[v.studentId],
          ),
      ];
      _regroup();
      loading = false;
    } catch (e) {
      if (run != _run) return;
      error = e;
      loading = false;
    }
    _notify();
  }

  void setWithFinished(bool value) {
    withFinished = value;
    _regroup();
    _notify();
  }

  /// Saves the HARGA box of one voucher and shows it at once.
  Future<void> setPriceNote(StudentClassTerm term, String note) async {
    await _source.setPriceNote(term.id, note);
    _rows = [
      for (final r in _rows)
        if (r.term.id == term.id)
          TermSheetRow(
            term: _withNote(r.term, note.trim()),
            chineseName: r.chineseName,
            latinName: r.latinName,
            pinyinName: r.pinyinName,
            cells: r.cells,
            left: r.left,
            lastDateKey: r.lastDateKey,
          )
        else
          r,
    ];
    _regroup();
    _notify();
  }

  static StudentClassTerm _withNote(StudentClassTerm t, String note) =>
      StudentClassTerm(
        id: t.id,
        studentId: t.studentId,
        packageSize: t.packageSize,
        sessionsRemaining: t.sessionsRemaining,
        sessionsUsed: t.sessionsUsed,
        status: t.status,
        startDate: t.startDate,
        deadlineDate: t.deadlineDate,
        createdBy: t.createdBy,
        notes: t.notes,
        voucherCode: t.voucherCode,
        purchasedAt: t.purchasedAt,
        createdAt: t.createdAt,
        sourceInvoiceId: t.sourceInvoiceId,
        nameChinese: t.nameChinese,
        sessionsBooked: t.sessionsBooked,
        source: t.source,
        sessionsForfeited: t.sessionsForfeited,
        classDay: t.classDay,
        validDays: t.validDays,
        priceNote: note,
      );

  void _regroup() {
    groups = TermSheet.group(_rows,
        todayKey: todayKey,
        withFinished: withFinished,
        finishedDays: finishedDays);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    AppRefresh.tick.removeListener(load);
    super.dispose();
  }
}
