import '../../core/refresh/app_refresh.dart';
import 'package:flutter/foundation.dart';

import '../../core/paging/date_range.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../models/exercise_result.dart';
import '../../models/invoice.dart';
import '../../models/student_class_term.dart';
import '../../services/admin_ops_report_service.dart';
import '../../services/admin_report_service.dart';
import '../../services/firestore_service.dart';

/// Everything the Reports tab computes from, read once.
class ReportsData {
  const ReportsData({
    required this.users,
    required this.exercises,
    required this.terms,
    required this.attendance,
    required this.sessions,
    required this.invoices,
    required this.assignments,
    required this.results,
  });

  final List<AppUser> users;
  final List<Exercise> exercises;
  final List<StudentClassTerm> terms;
  final List<AttendanceRecord> attendance;
  final List<ClassSession> sessions;
  final List<Invoice> invoices;
  final List<ExerciseAssignment> assignments;
  final List<ExerciseResult> results;
}

/// Where the Reports tab gets its data. Attendance and classes are read
/// from [fromDay] (yyyy-MM-dd) onwards only: they are the two collections
/// that grow with every class.
abstract class ReportsSource {
  Future<ReportsData> load({required String fromDay});
}

class FirebaseReportsSource implements ReportsSource {
  FirebaseReportsSource(this._firestore);

  final FirestoreService _firestore;

  @override
  Future<ReportsData> load({required String fromDay}) async {
    final f = _firestore;
    final users = f.watchAllUsers().first;
    final exercises = f.watchAllExercises().first;
    final terms = f.watchAllClassTerms().first;
    final attendance = f.attendanceSince(fromDay);
    final sessions = f.classSessionsSince(fromDay);
    final invoices = f.watchAllInvoices().first;
    final assignments = f.watchAllExerciseAssignments().first;
    final results = f.watchAllExerciseResults().first;
    return ReportsData(
      users: await users,
      exercises: await exercises,
      terms: await terms,
      attendance: await attendance,
      sessions: await sessions,
      invoices: await invoices,
      assignments: await assignments,
      results: await results,
    );
  }
}

/// Admin → Reports. Reads the data once (not live) for the chosen period
/// and builds the platform and operational reports from it. Press
/// [refresh] for newer numbers.
class AdminReportsViewModel extends ChangeNotifier {
  AdminReportsViewModel(
    this._source, {
    MonthPeriod? period,
    DateTime Function()? now,
    bool autoLoad = true,
  })  : _now = now ?? DateTime.now,
        _period = period ?? MonthPeriod.thisMonth() {
    // Owner 2026-12-15: the top-bar Refresh reads the period again.
    AppRefresh.tick.addListener(_onAppRefresh);
    if (autoLoad) load();
  }

  void _onAppRefresh() {
    if (!_disposed) refresh();
  }

  /// Retention counts a student as active when they came in the last 30 days.
  static const activeWindowDays = 30;

  final ReportsSource _source;
  final DateTime Function() _now;

  MonthPeriod _period;
  ReportsData? _data;
  String? _loadedFrom;
  DateTime? _loadedAt;
  Object? _error;
  bool _loading = false;
  int _token = 0;
  bool _disposed = false;

  AdminReportData? _report;
  AdminOpsReportData? _ops;

  MonthPeriod get period => _period;
  bool get loading => _loading;
  Object? get error => _error;
  DateTime? get loadedAt => _loadedAt;
  bool get ready => _data != null;
  int get termCount => _data?.terms.length ?? 0;

  List<ReportMonth> get months => ReportMonth.range(_period.from, _period.to);

  /// First day read for [period]: its first day, or 30 days back for the
  /// retention window, whichever is earlier.
  static String fromDayFor(MonthPeriod period, DateTime now) {
    final window = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: activeWindowDays));
    final start = period.from.isBefore(window) ? period.from : window;
    return DateRangeSel.isoDay(start);
  }

  AdminReportData get report => _report ??= AdminReportService.build(
        users: _data!.users,
        exercises: _data!.exercises,
        classTerms: _data!.terms,
        months: months,
      );

  AdminOpsReportData get ops => _ops ??= AdminOpsReportService.build(
        users: _data!.users,
        exercises: _data!.exercises,
        classTerms: _data!.terms,
        attendance: _data!.attendance,
        sessions: _data!.sessions,
        invoices: _data!.invoices,
        assignments: _data!.assignments,
        results: _data!.results,
        now: _now(),
        months: months,
      );

  /// A later period is already covered by what was read; an earlier one
  /// reads again.
  Future<void> setPeriod(MonthPeriod p) async {
    _period = p;
    _report = null;
    _ops = null;
    final need = fromDayFor(p, _now());
    final have = _loadedFrom;
    if (have == null || need.compareTo(have) < 0) {
      await load();
    } else {
      _notify();
    }
  }

  Future<void> refresh() => load();

  Future<void> load() async {
    final token = ++_token;
    final from = fromDayFor(_period, _now());
    _loading = true;
    _error = null;
    _notify();
    try {
      final data = await _source.load(fromDay: from);
      if (token != _token) return;
      _data = data;
      _loadedFrom = from;
      _loadedAt = _now();
      _report = null;
      _ops = null;
    } catch (e) {
      if (token != _token) return;
      _error = e;
    }
    _loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    AppRefresh.tick.removeListener(_onAppRefresh);
    super.dispose();
  }
}
