import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/paging/paged_controller.dart';
import '../../models/app_user.dart';
import '../../services/firestore_service.dart';
import '../../services/promotion_service.dart';

enum UserSortColumn { name, role, joined, status }

/// What the Users list asks the database for. Search, role and status are
/// part of the query (Build 9A), so a person not on page 1 is still found.
@immutable
class UsersFilter {
  const UsersFilter({this.role, this.status, this.search = '', this.level});

  /// null = every role; [AdminUsersViewModel.approvalFilter] = the Approval
  /// page instead of the list.
  final String? role;

  /// null, 'active' or 'inactive'.
  final String? status;
  final String search;

  /// 'HSK 1' … 'HSK 6' inside the Students tab (owner 2026-12-15); null =
  /// every level. Ignored for the other roles.
  final String? level;

  /// The level the query uses: only on the Students tab.
  String? get studentLevel =>
      role == AppConstants.roleStudent ? level : null;

  bool? get active => status == 'active'
      ? true
      : status == 'inactive'
          ? false
          : null;

  UsersFilter copyWith({String? role, String? status, String? search,
          String? level,
          bool clearRole = false, bool clearStatus = false,
          bool clearLevel = false}) =>
      UsersFilter(
        role: clearRole ? null : (role ?? this.role),
        status: clearStatus ? null : (status ?? this.status),
        search: search ?? this.search,
        level: clearLevel ? null : (level ?? this.level),
      );

  @override
  bool operator ==(Object other) =>
      other is UsersFilter &&
      other.role == role &&
      other.status == status &&
      other.search == search &&
      other.level == level;

  @override
  int get hashCode => Object.hash(role, status, search, level);
}

/// The numbers on the role chips, the Approval badge and the "not in the
/// search yet" notice.
@immutable
class UserCounts {
  const UserCounts({
    this.byRole = const {},
    this.byLevel = const {},
    this.pending = 0,
    this.notIndexed = 0,
  });

  final Map<String?, int> byRole;

  /// Listed students per HSK level ('HSK 1' … 'HSK 6').
  final Map<String, int> byLevel;
  final int pending;
  final int notIndexed;
}

abstract class UsersSource {
  PageSource<AppUser> page(UsersFilter filter);
  Future<UserCounts> counts();

  /// `中文名 (Latin name)` of the children of the parents on the page.
  Future<Map<String, String>> childLabels(Set<String> studentIds);
  Future<void> setActive(List<String> uids, bool active);

  /// The students that could not be changed.
  Future<List<String>> setLevel(List<String> uids, String level, String reason);
  Future<int> rebuildSearch();
}

class FirebaseUsersSource implements UsersSource {
  FirebaseUsersSource(this._firestore, {PromotionService? promotions})
      : _promotions = promotions ?? PromotionService();

  final FirestoreService _firestore;
  final PromotionService _promotions;

  static const roles = [
    null,
    AppConstants.roleAdmin,
    AppConstants.roleTeacher,
    AppConstants.roleStudent,
    AppConstants.roleParent,
  ];

  @override
  PageSource<AppUser> page(UsersFilter f) => _firestore.userSource(
        _firestore.userListQuery(
            role: f.role,
            active: f.active,
            search: f.search,
            level: f.studentLevel),
      );

  @override
  Future<UserCounts> counts() async {
    final counts = await Future.wait([
      for (final r in roles) _firestore.countOf(_firestore.userListQuery(role: r)),
    ]);
    final levels = await Future.wait([
      for (final lv in AppConstants.hskLevels)
        _firestore.countOf(_firestore.userListQuery(
            role: AppConstants.roleStudent, level: lv)),
    ]);
    final pending = await _firestore.pendingRegistrations();
    final notIndexed = await _firestore.usersNotIndexed();
    return UserCounts(
      byRole: {for (var i = 0; i < roles.length; i++) roles[i]: counts[i]},
      byLevel: {
        for (var i = 0; i < AppConstants.hskLevels.length; i++)
          AppConstants.hskLevels[i]: levels[i],
      },
      pending: pending,
      notIndexed: notIndexed,
    );
  }

  @override
  Future<Map<String, String>> childLabels(Set<String> studentIds) =>
      _promotions.staffLabels(studentIds);

  @override
  Future<void> setActive(List<String> uids, bool active) =>
      _firestore.setUsersActive(uids, active);

  @override
  Future<List<String>> setLevel(
          List<String> uids, String level, String reason) =>
      _promotions.setLevel(uids, level, reason: reason);

  @override
  Future<int> rebuildSearch() => _firestore.rebuildUserSearch();
}

/// Admin → Users. The list is read a page at a time (25, by name) for the
/// role, status and search; sorting by a column sorts the page on screen.
/// Ticked rows take bulk actions (never admin accounts).
class AdminUsersViewModel extends ChangeNotifier {
  AdminUsersViewModel(
    this._source, {
    this.searchDelay = const Duration(milliseconds: 350),
    bool autoLoad = true,
    UsersFilter initialFilter = const UsersFilter(),
  }) : filter = initialFilter {
    pages = PagedController<AppUser>(
      build: (_) => _source.page(filter),
      autoLoad: autoLoad,
    )..addListener(_onPage);
    if (autoLoad) loadCounts();
  }

  static const approvalFilter = '__approval';

  final UsersSource _source;
  final Duration searchDelay;
  late final PagedController<AppUser> pages;
  Timer? _searchTimer;
  bool _disposed = false;

  UsersFilter filter;
  UserSortColumn sortColumn = UserSortColumn.name;
  bool sortAscending = true;
  UserCounts counts = const UserCounts();
  Map<String, String> childLabels = const {};
  Set<String> selected = {};
  bool busy = false;

  bool get showsApproval => filter.role == approvalFilter;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── filters ──

  /// Search is a query: wait for the typing to stop.
  void setSearch(String text) {
    filter = filter.copyWith(search: text);
    _notify();
    _searchTimer?.cancel();
    _searchTimer = Timer(searchDelay, pages.reload);
  }

  void setRole(String? role) {
    if (role == filter.role) return;
    // A level belongs to the Students tab; another tab starts without one.
    filter = role == null
        ? filter.copyWith(clearRole: true, clearLevel: true)
        : filter.copyWith(role: role, clearLevel: true);
    selected = {};
    _notify();
    if (!showsApproval) pages.reload();
  }

  /// The HSK row of the Students tab; null = every level.
  void setLevelFilter(String? level) {
    if (level == filter.level) return;
    filter = level == null
        ? filter.copyWith(clearLevel: true)
        : filter.copyWith(level: level);
    selected = {};
    _notify();
    pages.reload();
  }

  void setStatus(String? status) {
    filter = status == null
        ? filter.copyWith(clearStatus: true)
        : filter.copyWith(status: status);
    _notify();
    pages.reload();
  }

  // ── sorting ──

  void sortBy(UserSortColumn column) {
    if (sortColumn == column) {
      sortAscending = !sortAscending;
    } else {
      sortColumn = column;
      sortAscending = true;
    }
    _notify();
  }

  void sortById(String columnId) => sortBy(UserSortColumn.values.firstWhere(
        (c) => c.name == columnId,
        orElse: () => sortColumn,
      ));

  void setSort(UserSortColumn column, bool ascending) {
    sortColumn = column;
    sortAscending = ascending;
    _notify();
  }

  static String listName(AppUser u) => u.isStudent ? u.staffLabel : u.name;

  static int _roleOrder(AppUser u) => switch (u.role) {
        AppConstants.roleAdmin => 0,
        AppConstants.roleTeacher => 1,
        AppConstants.roleParent => 2,
        _ => 3,
      };

  /// The page on screen without accounts waiting for approval, sorted by
  /// the chosen column. [roleLabel] breaks ties inside a role group.
  List<AppUser> visible(String Function(AppUser) roleLabel) {
    final users = pages.items.where((u) => !u.awaitsApproval).toList();
    int byName(AppUser a, AppUser b) =>
        listName(a).toLowerCase().compareTo(listName(b).toLowerCase());
    users.sort((a, b) {
      final int c;
      switch (sortColumn) {
        case UserSortColumn.name:
          c = byName(a, b);
        case UserSortColumn.role:
          final r = _roleOrder(a).compareTo(_roleOrder(b));
          c = r != 0 ? r : roleLabel(a).compareTo(roleLabel(b));
        case UserSortColumn.joined:
          final x = a.createdAt, y = b.createdAt;
          c = x == null && y == null
              ? 0
              : x == null
                  ? 1
                  : y == null
                      ? -1
                      : x.compareTo(y);
        case UserSortColumn.status:
          c = a.active == b.active ? byName(a, b) : (a.active ? -1 : 1);
      }
      return sortAscending ? c : -c;
    });
    return users;
  }

  // ── selection and bulk actions ──

  void setSelected(Set<String> keys) {
    selected = keys;
    _notify();
  }

  void clearSelection() => setSelected({});

  /// Ticked users still in the list; admin accounts never take bulk actions.
  List<AppUser> selectedUsers(List<AppUser> users) => [
        for (final u in users)
          if (selected.contains(u.uid) && !u.isAdmin) u,
      ];

  /// Runs [action], then clears the ticks and reloads. Errors are passed on
  /// for the screen to show.
  Future<T> runBulk<T>(Future<T> Function() action) async {
    busy = true;
    _notify();
    try {
      final r = await action();
      selected = {};
      reload();
      return r;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> bulkSetActive(List<AppUser> users, bool active) =>
      runBulk(() => _source.setActive([for (final u in users) u.uid], active));

  /// Returns the students that could not be changed; they stay ticked.
  Future<List<AppUser>> bulkSetLevel(List<AppUser> students, String level,
      {String reason = ''}) async {
    final failed = await runBulk(() =>
        _source.setLevel([for (final u in students) u.uid], level, reason));
    if (failed.isNotEmpty) setSelected(failed.toSet());
    return [
      for (final u in students)
        if (failed.contains(u.uid)) u,
    ];
  }

  Future<void> toggleActive(AppUser user) async {
    await _source.setActive([user.uid], !user.active);
    reload();
  }

  Future<int> rebuildSearch() => runBulk(_source.rebuildSearch);

  // ── loading ──

  void reload() {
    pages.reload();
    loadCounts();
  }

  Future<void> loadCounts() async {
    try {
      final c = await _source.counts();
      if (_disposed) return;
      counts = c;
      _notify();
    } catch (e) {
      debugPrint('user counts: $e');
    }
  }

  Future<void> _onPage() async {
    final ids = {
      for (final u in pages.items)
        if (u.isParent) ...u.studentIds,
    }.where((id) => !childLabels.containsKey(id)).toSet();
    if (ids.isEmpty) return;
    try {
      final found = await _source.childLabels(ids);
      if (_disposed) return;
      childLabels = {...childLabels, for (final id in ids) id: found[id] ?? ''};
      _notify();
    } catch (e) {
      debugPrint('child labels: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    pages.dispose();
    super.dispose();
  }
}
