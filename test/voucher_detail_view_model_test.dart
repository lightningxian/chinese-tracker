import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:chinese_tracker/features/admin/voucher_detail_view_model.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/class_session.dart';
import 'package:chinese_tracker/models/invoice.dart';
import 'package:chinese_tracker/models/student_class_term.dart';
import 'package:chinese_tracker/models/voucher_timeline.dart';

class FakeSource implements VoucherDetailSource {
  final term = StreamController<StudentClassTerm?>.broadcast();
  final ledger = StreamController<List<VoucherLedgerEntry>>.broadcast();
  final visits = StreamController<List<AttendanceRecord>>.broadcast();
  final detailCalls = <List<String>>[];
  final removed = <String>[];
  final added = <String>[];
  String? refuse;

  @override
  Stream<StudentClassTerm?> watchTerm(String termId) => term.stream;
  @override
  Stream<List<VoucherLedgerEntry>> watchLedger(String studentId) => ledger.stream;
  @override
  Stream<List<AttendanceRecord>> watchVisits(String studentId) => visits.stream;
  @override
  Future<String> studentLabel(String studentId) async => '张三 (Budi)';
  @override
  Future<Invoice?> invoice(String invoiceId) async => null;
  @override
  Future<Map<String, VoucherClassInfo>> classes(List<String> ids) async {
    detailCalls.add(ids);
    return {
      for (final id in ids)
        id: VoucherClassInfo(title: 'Class $id', teachers: 'Bu Ani', startMinutes: 600, endMinutes: 690),
    };
  }

  @override
  Future<Map<String, List<VoucherClassmate>>> classmates(List<String> ids, String studentId) async =>
      {for (final id in ids) id: const [VoucherClassmate('李四 (Andi)', 'hadir')]};
  @override
  Future<Map<String, String>> notes(List<String> ids) async =>
      {if (ids.contains('a')) 'a': 'Budi was quiet today'};
  @override
  Future<List<ClassSession>> classesOn(String dateKey) async => const [];
  @override
  Future<void> removeClass(
      {required String termId, required String sessionId, required String reason}) async {
    if (refuse != null) throw VoucherEditException(refuse!);
    removed.add('$termId/$sessionId/$reason');
  }

  @override
  Future<void> addClass(
      {required String termId,
      required String sessionId,
      required String status,
      required String reason}) async {
    if (refuse != null) throw VoucherEditException(refuse!);
    added.add('$termId/$sessionId/$status/$reason');
  }
}

const voucher = StudentClassTerm(
  id: 'T1',
  studentId: 's1',
  packageSize: 8,
  sessionsRemaining: 6,
  sessionsUsed: 2,
  status: 'active',
  startDate: '2026-11-01',
  deadlineDate: '2027-01-01',
  voucherCode: '2026_12_005',
);

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('builds the history and reads each class once', () async {
    final src = FakeSource();
    final vm = VoucherDetailViewModel(termId: 'T1', source: src)..start();
    src.term.add(voucher);
    await settle();
    src.ledger.add(const [
      VoucherLedgerEntry(
          id: 'a_s1',
          kind: 'session',
          termId: 'T1',
          sessionId: 'a',
          sessionDate: '2026-11-10',
          status: 'hadir',
          sessions: -1),
    ]);
    src.visits.add(const []);
    await settle();
    await settle();

    expect(vm.loading, isFalse);
    expect(vm.studentLabel, '张三 (Budi)');
    expect(vm.events.single.sessionId, 'a');
    expect(vm.classInfo['a']!.title, 'Class a');
    expect(vm.classmates['a']!.single.name, '李四 (Andi)');
    expect(vm.notes['a'], 'Budi was quiet today');

    // A new snapshot does not read the same class again.
    src.visits.add(const []);
    await settle();
    expect(src.detailCalls.where((c) => c.contains('a')).length, 1);
    vm.dispose();
  });

  test('remove and add go to the function; a refusal comes back as its reason', () async {
    final src = FakeSource();
    final vm = VoucherDetailViewModel(termId: 'T1', source: src)..start();
    src.term.add(voucher);
    await settle();
    src.ledger.add(const [
      VoucherLedgerEntry(
          id: 'a_s1',
          kind: 'session',
          termId: 'T1',
          sessionId: 'a',
          sessionDate: '2026-11-10',
          status: 'hadir',
          sessions: -1),
    ]);
    src.visits.add(const []);
    await settle();

    expect(await vm.remove(vm.events.single, 'wrong student'), isNull);
    expect(src.removed, ['T1/a/wrong student']);
    expect(await vm.add('b', 'alpa', 'missing'), isNull);
    expect(src.added, ['T1/b/alpa/missing']);

    src.refuse = 'no_sessions';
    expect(await vm.add('c', 'hadir', 'x'), 'no_sessions');
    vm.dispose();
  });

  test('a missing voucher says so', () async {
    final src = FakeSource();
    final vm = VoucherDetailViewModel(termId: 'gone', source: src)..start();
    src.term.add(null);
    await settle();
    expect(vm.notFound, isTrue);
    expect(vm.loading, isFalse);
    vm.dispose();
  });
}
