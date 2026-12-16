import 'package:chinese_tracker/features/admin/term_sheet_view_model.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/student_class_term.dart';
import 'package:chinese_tracker/models/term_sheet.dart';
import 'package:chinese_tracker/models/voucher_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

StudentClassTerm _term(String id,
        {int size = 16,
        int used = 0,
        String status = StudentClassTerm.statusActive,
        String deadline = '2027-02-01',
        String student = 'u1',
        String code = ''}) =>
    StudentClassTerm(
      id: id,
      studentId: student,
      packageSize: size,
      sessionsRemaining: size - used,
      sessionsUsed: used,
      status: status,
      startDate: '2026-10-01',
      deadlineDate: deadline,
      voucherCode: code.isEmpty ? id : code,
    );

VoucherLedgerEntry _used(String term, String date, {bool removed = false}) => VoucherLedgerEntry(
      id: '${date}_$term',
      kind: 'session',
      termId: term,
      sessionId: 's$date',
      sessionDate: date,
      sessions: -1,
      removed: removed,
    );

AttendanceRecord _booking(String term, String date) => AttendanceRecord(
      id: 'b$date',
      sessionId: 'b$date',
      studentId: 'u1',
      teacherId: 't',
      sessionDate: date,
      sessionTitle: 'Class',
      startMinutes: 960,
      endMinutes: 1080,
      attended: false,
      joinedBy: 'student',
      classTermId: term,
      booked: true,
    );

void main() {
  test('dates fill the boxes in order; removed classes do not; bookings follow', () {
    final row = TermSheetRow.build(
      term: _term('v1', used: 3),
      ledger: [
        _used('v1', '2026-12-05'),
        _used('v1', '2026-10-12'),
        _used('v1', '2026-11-03'),
        _used('v1', '2026-11-04', removed: true),
      ],
      visits: [_booking('v1', '2026-12-19')],
    );
    expect(row.cells.length, 16);
    expect(row.cells.take(4).map((c) => c.label), ['12/10', '3/11', '5/12', '19/12']);
    expect(row.cells[3].kind, TermCellKind.booked);
    expect(row.cells[4].kind, TermCellKind.empty);
    expect(row.left, 13);
  });

  test('used sessions with no history (paper / typed) come first as ✓', () {
    final row = TermSheetRow.build(
      term: _term('v2', size: 8, used: 5),
      ledger: [_used('v2', '2026-12-10')],
      visits: const [],
    );
    expect(row.cells.map((c) => c.label).take(6), ['✓', '✓', '✓', '✓', '10/12', '']);
    expect(row.left, 3);
  });

  test('colours: 0 left = finished, 1 left = last one', () {
    final done = TermSheetRow.build(term: _term('a', size: 8, used: 8), ledger: const [], visits: const []);
    final last = TermSheetRow.build(term: _term('b', size: 8, used: 7), ledger: const [], visits: const []);
    expect(done.finished, isTrue);
    expect(last.lastOne, isTrue);
  });

  test('groups: 16 before 8, sorted by name, finished only when recent', () {
    const alice = AppUser(uid: 'u1', email: '', name: 'Alice', role: 'student');
    const bob = AppUser(uid: 'u2', email: '', name: 'Bob', role: 'student');
    TermSheetRow r(StudentClassTerm t, AppUser u, [List<VoucherLedgerEntry> l = const []]) =>
        TermSheetRow.build(term: t, ledger: l, visits: const [], student: u);
    final rows = [
      r(_term('b16', student: 'u2'), bob),
      r(_term('a16'), alice),
      r(_term('a8', size: 8), alice),
      // Ran out last week: shown (red); ran out in August: not shown.
      r(_term('old', size: 8, used: 8, status: StudentClassTerm.statusDepleted, deadline: '2026-08-01'), alice,
          [_used('old', '2026-12-10')]),
      r(_term('ancient', size: 8, used: 8, status: StudentClassTerm.statusDepleted, deadline: '2026-08-01'),
          alice, [_used('ancient', '2026-08-01')]),
    ];
    final g = TermSheet.group(rows, todayKey: '2026-12-16');
    expect(g.map((x) => x.packageSize), [16, 8]);
    expect(g[0].rows.map((x) => x.term.id), ['a16', 'b16']);
    expect(g[1].rows.map((x) => x.term.id), ['a8', 'old']);
    final active = TermSheet.group(rows, todayKey: '2026-12-16', withFinished: false);
    expect(active[1].rows.map((x) => x.term.id), ['a8']);
  });

  test('pinyin name from the Chinese name; rows in pinyin order like the paper', () {
    TermSheetRow r(String id, String cn, String latin) => TermSheetRow.build(
          term: _term(id, student: id),
          ledger: const [],
          visits: const [],
          student: AppUser(uid: id, email: '', name: latin, role: 'student', nameChinese: cn),
        );
    final rows = [r('a', '谢期娥', 'Aikiyo'), r('b', '蔡国征', 'Felix'), r('c', '', 'Bryan')];
    expect(rows[0].pinyinName, 'Xie Qi E');
    final g = TermSheet.group(rows, todayKey: '2026-12-16');
    expect(g.single.rows.map((x) => x.term.id), ['c', 'b', 'a'], reason: 'Bryan, Cai, Xie');
  });

  test('two vouchers of one student are two rows', () {
    final rows = [
      TermSheetRow.build(term: _term('x1', code: '2026_12_014'), ledger: const [], visits: const []),
      TermSheetRow.build(term: _term('x2', code: '2026_12_015'), ledger: const [], visits: const []),
    ];
    expect(TermSheet.group(rows, todayKey: '2026-12-16').single.rows.length, 2);
  });

  test('view model loads, groups and saves the price note', () async {
    final src = _FakeSource();
    final vm = TermSheetViewModel(src, now: () => DateTime(2026, 12, 16));
    await vm.load();
    expect(vm.loading, isFalse);
    expect(vm.groups.single.rows.single.cells.first.label, '1/12');
    expect(vm.groups.single.rows.single.latinName, 'Alice');
    await vm.setPriceNote(vm.groups.single.rows.single.term, ' BARU ');
    expect(src.notes['v1'], ' BARU ');
    expect(vm.groups.single.rows.single.term.priceNote, 'BARU');
    vm.dispose();
  });

  test('csv rows carry the title, header, boxes and SISA', () {
    final rows = [TermSheetRow.build(term: _term('v', size: 8, used: 1), ledger: [_used('v', '2026-12-01')], visits: const [])];
    final csv = TermSheet.csvRows(TermSheet.group(rows, todayKey: '2026-12-16'),
        title: (s) => '$s × PERTEMUAN', header: ['No', 'CN', 'ID', 'Voucher', 'Harga']);
    expect(csv[0], ['8 × PERTEMUAN']);
    expect(csv[1].last, 'SISA');
    expect(csv[2][6], '1/12');
    expect(csv[2].last, 7);
  });
}

class _FakeSource implements TermSheetSource {
  final notes = <String, String>{};

  @override
  Future<List<StudentClassTerm>> loadVouchers({required String sinceKey}) async => [_term('v1', used: 1)];

  @override
  Future<List<VoucherLedgerEntry>> loadLedger(List<String> termIds) async => [_used('v1', '2026-12-01')];

  @override
  Future<List<AttendanceRecord>> loadVisits(List<String> termIds) async => const [];

  @override
  Future<Map<String, AppUser>> loadStudents(List<String> studentIds) async =>
      {'u1': const AppUser(uid: 'u1', email: '', name: 'Alice', role: 'student')};

  @override
  Future<void> setPriceNote(String termId, String note) async => notes[termId] = note;
}
