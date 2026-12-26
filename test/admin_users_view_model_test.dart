// Review 2026-12-10: the admin Users list rules, tested without Firebase
// through AdminUsersViewModel and a fake data source.
import 'package:chinese_tracker/core/paging/paged_controller.dart';
import 'package:chinese_tracker/features/admin/admin_users_view_model.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:flutter_test/flutter_test.dart';

AppUser _u(String uid, String name, String role,
        {bool active = true, DateTime? created, List<String> kids = const []}) =>
    AppUser(
      uid: uid,
      email: '$uid@x',
      name: name,
      role: role,
      active: active,
      createdAt: created,
      studentIds: kids,
    );

final _all = [
  _u('s1', 'Citra', 'student', created: DateTime(2026, 3)),
  _u('a1', 'Admin', 'admin', created: DateTime(2026, 1)),
  _u('t1', 'Budi', 'teacher', active: false, created: DateTime(2026, 2)),
  _u('p1', 'Ani', 'parent', kids: const ['s1'], created: DateTime(2026, 4)),
];

class _FakeSource implements UsersSource {
  final filters = <UsersFilter>[];
  final labelCalls = <Set<String>>[];
  final activeCalls = <(List<String>, bool)>[];
  final levelCalls = <(List<String>, String)>[];
  String? levelFails;
  int countCalls = 0;
  Object? failWith;

  @override
  PageSource<AppUser> page(UsersFilter f) {
    filters.add(f);
    return ListPageSource([
      for (final u in _all)
        if ((f.role == null || u.role == f.role) &&
            (f.active == null || u.active == f.active) &&
            u.name.toLowerCase().startsWith(f.search.toLowerCase()))
          u,
    ]);
  }

  @override
  Future<UserCounts> counts() async {
    countCalls++;
    return const UserCounts(byRole: {null: 4, 'student': 1}, pending: 2, notIndexed: 0);
  }

  @override
  Future<Map<String, String>> childLabels(Set<String> ids) async {
    labelCalls.add(ids);
    return {'s1': '陈 (Citra)'};
  }

  @override
  Future<void> setActive(List<String> uids, bool active) async {
    if (failWith != null) throw failWith!;
    activeCalls.add((uids, active));
  }

  @override
  Future<List<String>> setLevel(
      List<String> uids, String level, String reason) async {
    levelCalls.add((uids, level));
    return [for (final id in uids) if (id == levelFails) id];
  }

  @override
  Future<int> rebuildSearch() async => 4;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  String role(AppUser u) => u.role;

  test('first load: the page, counts, children of parents once', () async {
    final source = _FakeSource();
    final vm = AdminUsersViewModel(source);
    await _settle();
    expect(vm.visible(role).map((u) => u.uid), ['a1', 'p1', 't1', 's1']); // by name
    expect(vm.counts.pending, 2);
    expect(vm.counts.byRole[null], 4);
    expect(source.labelCalls, [
      {'s1'}
    ]);
    expect(vm.childLabels, {'s1': '陈 (Citra)'});
    vm.dispose();
  });

  test('sorting: by role order, by joined date, by status, and back', () async {
    final vm = AdminUsersViewModel(_FakeSource());
    await _settle();
    vm.sortBy(UserSortColumn.role);
    expect(vm.visible(role).map((u) => u.role), ['admin', 'teacher', 'parent', 'student']);
    vm.sortBy(UserSortColumn.role); // second tap: descending
    expect(vm.visible(role).first.role, 'student');
    vm.sortBy(UserSortColumn.joined);
    expect(vm.sortAscending, isTrue);
    expect(vm.visible(role).map((u) => u.uid), ['a1', 't1', 's1', 'p1']);
    vm.setSort(UserSortColumn.status, true);
    expect(vm.visible(role).last.uid, 't1', reason: 'inactive last');
    vm.sortById('name');
    expect(vm.sortColumn, UserSortColumn.name);
    vm.dispose();
  });

  test('role, status and search are queries; search waits for typing to stop',
      () async {
    final source = _FakeSource();
    final vm = AdminUsersViewModel(source, searchDelay: const Duration(milliseconds: 20));
    await _settle();
    vm.setSelected({'s1'});
    vm.setRole('teacher');
    expect(vm.selected, isEmpty, reason: 'a new role clears the ticks');
    await _settle();
    expect(source.filters.last.role, 'teacher');
    vm.setStatus('inactive');
    await _settle();
    expect(vm.visible(role).map((u) => u.uid), ['t1']);
    vm.setRole(null);
    vm.setStatus(null);
    final before = source.filters.length;
    vm.setSearch('c');
    vm.setSearch('ci');
    expect(source.filters.length, before, reason: 'not yet');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(source.filters.length, before + 1, reason: 'one read after typing');
    expect(source.filters.last.search, 'ci');
    expect(vm.visible(role).map((u) => u.uid), ['s1']);
    vm.dispose();
  });

  test('owner 2026-12-15: Students tab first, split by HSK level', () async {
    final source = _FakeSource();
    final vm = AdminUsersViewModel(source,
        initialFilter: const UsersFilter(role: 'student'));
    await _settle();
    expect(source.filters.last.role, 'student');
    expect(source.filters.last.studentLevel, isNull);
    vm.setSelected({'s1'});
    vm.setLevelFilter('HSK 3');
    expect(vm.selected, isEmpty, reason: 'a new level clears the ticks');
    await _settle();
    expect(source.filters.last.studentLevel, 'HSK 3');
    final reads = source.filters.length;
    vm.setLevelFilter('HSK 3');
    await _settle();
    expect(source.filters.length, reads, reason: 'same level, no new read');
    vm.setRole('teacher');
    await _settle();
    expect(source.filters.last.level, isNull,
        reason: 'another tab starts without a level');
    expect(source.filters.last.studentLevel, isNull);
    // A level is only a query on the Students tab.
    expect(const UsersFilter(role: 'parent', level: 'HSK 1').studentLevel,
        isNull);
    vm.dispose();
  });

  test('the Approval chip shows its page without reading the list', () async {
    final source = _FakeSource();
    final vm = AdminUsersViewModel(source);
    await _settle();
    final reads = source.filters.length;
    vm.setRole(AdminUsersViewModel.approvalFilter);
    await _settle();
    expect(vm.showsApproval, isTrue);
    expect(source.filters.length, reads);
    vm.dispose();
  });

  test('bulk actions skip admins, clear the ticks and reload', () async {
    final source = _FakeSource();
    final vm = AdminUsersViewModel(source);
    await _settle();
    vm.setSelected({'a1', 's1', 't1'});
    final picked = vm.selectedUsers(vm.visible(role));
    expect(picked.map((u) => u.uid), ['t1', 's1']);
    final counts = source.countCalls;
    await vm.bulkSetActive(picked, false);
    expect(source.activeCalls.single.$1, ['t1', 's1']);
    expect(source.activeCalls.single.$2, isFalse);
    expect(vm.selected, isEmpty);
    expect(vm.busy, isFalse);
    expect(source.countCalls, counts + 1);
    await vm.bulkSetLevel([picked.first], 'HSK 2');
    expect(source.levelCalls.single.$1, ['t1']);
    expect(source.levelCalls.single.$2, 'HSK 2');
    vm.dispose();
  });

  test('Set level that misses one student keeps that one ticked', () async {
    final source = _FakeSource()..levelFails = 's1';
    final vm = AdminUsersViewModel(source);
    await _settle();
    vm.setSelected({'s1', 't1'});
    final missed =
        await vm.bulkSetLevel(vm.selectedUsers(vm.visible(role)), 'HSK 2');
    expect(missed.map((u) => u.uid), ['s1']);
    expect(vm.selected, {'s1'});
    expect(vm.busy, isFalse);
    vm.dispose();
  });

  test('a failed bulk action keeps the ticks and passes the error on', () async {
    final source = _FakeSource()..failWith = StateError('denied');
    final vm = AdminUsersViewModel(source);
    await _settle();
    vm.setSelected({'s1'});
    await expectLater(
        vm.bulkSetActive(vm.selectedUsers(vm.visible(role)), true),
        throwsA(isA<StateError>()));
    expect(vm.selected, {'s1'});
    expect(vm.busy, isFalse);
    vm.dispose();
  });
}
