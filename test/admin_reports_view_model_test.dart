import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:chinese_tracker/core/paging/date_range.dart';
import 'package:chinese_tracker/features/admin/admin_reports_view_model.dart';
import 'package:chinese_tracker/models/attendance_record.dart';

ReportsData _data({List<AttendanceRecord> attendance = const []}) =>
    ReportsData(
      users: const [],
      exercises: const [],
      terms: const [],
      attendance: attendance,
      sessions: const [],
      invoices: const [],
      assignments: const [],
      results: const [],
    );

class _FakeSource implements ReportsSource {
  final calls = <String>[];
  Object? failWith;
  Completer<ReportsData>? hold;

  @override
  Future<ReportsData> load({required String fromDay}) async {
    calls.add(fromDay);
    if (hold != null) return hold!.future;
    if (failWith != null) throw failWith!;
    return _data();
  }
}

void main() {
  final now = DateTime(2026, 12, 10, 9);
  DateTime clock() => now;

  test('reads from the period start or 30 days back, whichever is earlier',
      () {
    // This month: 30 days back (10 Nov) is earlier than 1 Dec.
    expect(
      AdminReportsViewModel.fromDayFor(MonthPeriod(DateTime(2026, 12), DateTime(2026, 12)), now),
      '2026-11-10',
    );
    // A longer period starts earlier than the window.
    expect(
      AdminReportsViewModel.fromDayFor(MonthPeriod(DateTime(2026, 7), DateTime(2026, 12)), now),
      '2026-07-01',
    );
  });

  test('loads once on start and builds the reports', () async {
    final source = _FakeSource();
    final vm = AdminReportsViewModel(source,
        period: MonthPeriod(DateTime(2026, 12), DateTime(2026, 12)), now: clock);
    expect(vm.loading, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(source.calls, ['2026-11-10']);
    expect(vm.ready, isTrue);
    expect(vm.loadedAt, now);
    expect(vm.ops.months.length, 1);
    expect(vm.report.totalUsers, 0);
    vm.dispose();
  });

  test('a later period reuses the data; an earlier one reads again', () async {
    final source = _FakeSource();
    final vm = AdminReportsViewModel(source,
        period: MonthPeriod(DateTime(2026, 7), DateTime(2026, 12)), now: clock);
    await Future<void>.delayed(Duration.zero);
    expect(source.calls, ['2026-07-01']);

    await vm.setPeriod(MonthPeriod(DateTime(2026, 12), DateTime(2026, 12)));
    expect(source.calls, ['2026-07-01'], reason: 'already covered');
    expect(vm.ops.months.length, 1, reason: 'reports follow the new period');

    await vm.setPeriod(MonthPeriod(DateTime(2026, 1), DateTime(2026, 12)));
    expect(source.calls, ['2026-07-01', '2026-01-01']);
    expect(vm.ops.months.length, 12);

    await vm.refresh();
    expect(source.calls.length, 3);
    vm.dispose();
  });

  test('a failed read is shown and can be retried', () async {
    final source = _FakeSource()..failWith = StateError('offline');
    final vm = AdminReportsViewModel(source, now: clock);
    await Future<void>.delayed(Duration.zero);
    expect(vm.error, isA<StateError>());
    expect(vm.ready, isFalse);
    expect(vm.loading, isFalse);

    source.failWith = null;
    await vm.refresh();
    expect(vm.error, isNull);
    expect(vm.ready, isTrue);
    vm.dispose();
  });

  test('an older read that finishes late does not replace a newer one',
      () async {
    final source = _FakeSource()..hold = Completer<ReportsData>();
    final first = source.hold!;
    final vm = AdminReportsViewModel(source, now: clock);
    source.hold = null;
    await vm.refresh(); // newer read finishes first
    expect(vm.ready, isTrue);
    final at = vm.loadedAt;

    first.complete(_data());
    await Future<void>.delayed(Duration.zero);
    expect(vm.loadedAt, at);
    expect(source.calls.length, 2);
    vm.dispose();
  });
}
