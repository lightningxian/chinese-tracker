import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/utils/csv_export.dart';
import '../../core/widgets/paging_bars.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_data_table.dart';
import '../../core/widgets/app_shell.dart';
import '../../core/widgets/table_tools.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../models/app_user.dart';
import 'registration_approval_view.dart';
import '../../services/firestore_service.dart';
import '../../services/placement_service.dart';
import 'admin_dashboard_widgets.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import 'admin_users_view_model.dart';

/// Students show the staff label (PLAN.md §3); other roles keep their name.
String _listName(AppUser u) => u.isStudent ? u.staffLabel : u.name;

/// Users table. Click a student's row to open their page (`/admin/users/:id`);
/// other roles open the edit form. Rows can be ticked to activate, deactivate
/// or set the HSK level in one go, and the list exports to CSV.
/// The Approval chip of the role tabs (Build 3).

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();

  /// Owner 2026-12-15: one tab per role, Students first; the Students tab
  /// splits again into HSK 1 … HSK 6.
  static const _tabRoles = <String?>[
    AppConstants.roleStudent,
    AppConstants.roleTeacher,
    AppConstants.roleParent,
    AppConstants.roleAdmin,
    null,
    AdminUsersViewModel.approvalFilter,
  ];
  late final TabController _tabs =
      TabController(length: _tabRoles.length, vsync: this)
        ..addListener(() {
          if (!_tabs.indexIsChanging) _vm.setRole(_tabRoles[_tabs.index]);
        });

  // Review 2026-12-10: the list logic (query, counts, sorting, selection,
  // bulk actions) lives in AdminUsersViewModel; this screen keeps the
  // layout, dialogs and messages.
  late final FirestoreService _firestore = context.read<FirestoreService>();
  late final AdminUsersViewModel _vm = AdminUsersViewModel(
    FirebaseUsersSource(_firestore),
    initialFilter: const UsersFilter(role: AppConstants.roleStudent),
  );

  List<String> _csvHeader(AppLocalizations l) => [
        l.adminUsersColName,
        l.identityNameChinese,
        l.commonEmail,
        l.adminUsersColRole,
        l.adminUsersColHsk,
        l.adminUsersColWhatsapp,
        l.identityParentName,
        l.adminUsersColParentPhone,
        l.attendanceJoined,
        l.profileWidgetStatus,
      ];

  List<Object?> _csvRow(AppLocalizations l, AppUser user) => [
        user.displayNameIndonesian,
        user.displayNameChinese ?? '',
        user.email,
        _roleLabel(l, user),
        user.isStudent ? (user.level ?? '') : '',
        user.displayWhatsapp ?? '',
        user.parentName ?? '',
        user.parentPhone ?? '',
        user.createdAt == null
            ? ''
            : DateFormat('yyyy-MM-dd').format(user.createdAt!),
        user.active ? l.historyStatusActive : l.profileWidgetInactive,
      ];

  static const _toolbarFieldHeight = 48.0;
  static const _colRoleWidth = 96.0;
  static const _colHskWidth = 72.0;
  static const _colJoinedWidth = 112.0;
  static const _colStatusWidth = 84.0;
  static const _colActionsWidth = 196.0;

  Map<String?, String> _statusFilterOptions(AppLocalizations l) => {
        null: l.adminUsersAllStatus,
        'active': l.historyStatusActive,
        'inactive': l.profileWidgetInactive,
      };

  @override
  void dispose() {
    _searchController.dispose();
    _tabs.dispose();
    _vm.dispose();
    super.dispose();
  }

  String _roleLabel(AppLocalizations l, AppUser user) => user.roleLocalized(l);

  Color _roleColor(AppUser user) {
    if (user.isAdmin) return adminPurple;
    if (user.isTeacher) return AppColors.navy;
    return AppColors.teal;
  }

  String _joinedLabel(AppUser user) {
    final created = user.createdAt;
    if (created == null) return '—';
    return AppDates.day(created);
  }

  String _hskLabel(AppUser user) {
    if (!user.isStudent) return '—';
    return user.level ?? '—';
  }

  /// Owner 2026-11-24: every row opens the person's profile page.
  void _openUser(AppUser user) => context.push('/admin/users/${user.uid}');

  /// Runs a bulk action and shows how it went.
  Future<void> _runBulk(Future<void> Function() action, String done) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      final text = e is _LevelNotSet
          ? l.adminUsersLevelFailed(e.names.length, e.names.join(', '))
          : friendlyError(e);
      messenger.showSnackBar(
        SnackBar(content: Text(text), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _bulkSetActive(List<AppUser> picked, bool active) {
    final l = context.l10n;
    final n = picked.length;
    return _runBulk(
      () => _vm.bulkSetActive(picked, active),
      active ? l.adminUsersActivated(n) : l.adminUsersDeactivated(n),
    );
  }

  Future<void> _bulkSetLevel(List<AppUser> students) async {
    final l = context.l10n;
    var level = AppConstants.hskLevels.contains(students.first.level)
        ? students.first.level!
        : AppConstants.hskLevels.first;
    var reason = '';
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l.adminUsersHskDialogTitle(students.length)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: level,
                    isExpanded: true,
                    items: [
                      for (final hsk in AppConstants.hskLevels)
                        DropdownMenuItem(value: hsk, child: Text(hsk)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => level = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    maxLength: 500,
                    decoration:
                        InputDecoration(labelText: l.adminUsersLevelReason),
                    onChanged: (v) => reason = v,
                  ),
                  Text(
                    l.adminUsersLevelTold,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, level),
              child: Text(l.adminUsersApply),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    await _runBulk(() async {
      final failed = await _vm.bulkSetLevel(students, chosen, reason: reason);
      if (failed.isNotEmpty) {
        throw _LevelNotSet([for (final u in failed) u.staffLabel]);
      }
    }, l.adminUsersLevelSet(students.length, chosen));
  }

  Widget _selectionBar(AppLocalizations l, List<AppUser> users) {
    final picked = _vm.selectedUsers(users);
    final students = picked.where((u) => u.isStudent).toList();
    return TableSelectionBar(
      count: picked.length,
      onClear: _vm.clearSelection,
      actions: [
        SelectionActionButton(
          label: l.adminUsersActivate,
          icon: Icons.check_circle_outline,
          onPressed: _vm.busy ? null : () => _bulkSetActive(picked, true),
        ),
        SelectionActionButton(
          label: l.adminUsersDeactivate,
          icon: Icons.block_outlined,
          onPressed: _vm.busy ? null : () => _bulkSetActive(picked, false),
        ),
        SelectionActionButton(
          label: students.isEmpty
              ? l.adminUsersSetHskLevel
              : l.adminUsersSetHskLevelCount(students.length),
          icon: Icons.signal_cellular_alt_outlined,
          onPressed:
              _vm.busy || students.isEmpty ? null : () => _bulkSetLevel(students),
        ),
      ],
    );
  }

  String _tabLabel(AppLocalizations l, String? role) => switch (role) {
        AppConstants.roleStudent => l.adminUsersTabStudents,
        AppConstants.roleTeacher => l.adminUsersTabTeachers,
        AppConstants.roleParent => l.adminUsersTabParents,
        AppConstants.roleAdmin => l.adminUsersTabAdmins,
        null => l.adminUsersAllRoles,
        _ => l.approvalChip,
      };

  /// One tab per role with its count (owner 2026-12-15), then All and
  /// Approval; the Students tab adds a row of HSK levels.
  Widget _roleTabs(AppLocalizations l) {
    final counts = _vm.counts.byRole;
    final pending = _vm.counts.pending;
    final tabs = TabBar(
      controller: _tabs,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: AppColors.primary,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
      dividerColor: AppColors.border,
      tabs: [
        for (final role in _tabRoles)
          if (role == AdminUsersViewModel.approvalFilter)
            Tab(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_tabLabel(l, role)),
                if (pending > 0) ...[
                  const SizedBox(width: 6),
                  Badge(
                    label: Text('$pending'),
                    backgroundColor: AppColors.error,
                  ),
                ],
              ]),
            )
          else
            // No number until it is known (never a false 0).
            Tab(
              text: counts.isEmpty
                  ? _tabLabel(l, role)
                  : '${_tabLabel(l, role)} (${counts[role] ?? 0})',
            ),
      ],
    );
    if (_vm.filter.role != AppConstants.roleStudent) return tabs;
    final byLevel = _vm.counts.byLevel;
    String withCount(String label, int? n) =>
        n == null ? label : '$label ($n)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tabs,
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(withCount(l.classAllLevels,
                  counts.isEmpty ? null : counts[AppConstants.roleStudent])),
              selected: _vm.filter.level == null,
              onSelected: (_) => _vm.setLevelFilter(null),
            ),
            for (final level in AppConstants.hskLevels)
              ChoiceChip(
                label: Text(withCount(level, byLevel[level])),
                selected: _vm.filter.level == level,
                onSelected: (_) => _vm.setLevelFilter(level),
              ),
          ],
        ),
      ],
    );
  }

  /// "Parent: Ibu Santoso" under a student, the children under a parent.
  String? _relationLabel(AppLocalizations l, AppUser user) {
    if (user.isParent) {
      final children = [
        for (final id in user.studentIds)
          if ((_vm.childLabels[id] ?? '').isNotEmpty) _vm.childLabels[id]!,
      ];
      if (children.isEmpty) return l.adminUsersNoChildLinked;
      final shown = children.take(3).join(', ');
      final more = children.length - 3;
      return more > 0
          ? l.adminUsersChildrenMore(shown, more)
          : l.adminUsersChildren(children.length, shown);
    }
    if (user.isStudent && (user.linkedParentName ?? '').isNotEmpty) {
      return l.adminUsersParentOf(user.linkedParentName!);
    }
    return null;
  }

  List<AppTableColumn<AppUser>> _buildColumns(BuildContext context) {
    final l = context.l10n;
    final metaStyle = TextStyle(
      fontSize: 12,
      color: AppColors.textSecondary,
    );

    return [
      AppTableColumn<AppUser>(
        id: UserSortColumn.name.name,
        label: l.adminUsersColName,
        sortable: true,
        cell: (user) => _UserNameCell(
          user: user,
          roleColor: _roleColor(user),
          detail: _relationLabel(l, user),
        ),
      ),
      AppTableColumn<AppUser>(
        id: UserSortColumn.role.name,
        label: l.adminUsersColRole,
        sortable: true,
        width: _colRoleWidth,
        cell: (user) => _RolePill(
          label: _roleLabel(l, user),
          color: _roleColor(user),
        ),
      ),
      AppTableColumn<AppUser>(
        id: 'hsk',
        label: l.adminUsersColHsk,
        width: _colHskWidth,
        cell: (user) => Text(
          _hskLabel(user),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: metaStyle,
        ),
      ),
      AppTableColumn<AppUser>(
        id: UserSortColumn.joined.name,
        label: l.attendanceJoined,
        sortable: true,
        width: _colJoinedWidth,
        cell: (user) => Text(
          _joinedLabel(user),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: metaStyle,
        ),
      ),
      AppTableColumn<AppUser>(
        id: UserSortColumn.status.name,
        label: l.profileWidgetStatus,
        sortable: true,
        width: _colStatusWidth,
        cell: (user) => Text(
          user.active ? l.historyStatusActive : l.profileWidgetInactive,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: user.active ? AppColors.success : AppColors.textSecondary,
          ),
        ),
      ),
      AppTableColumn<AppUser>(
        id: 'actions',
        label: l.adminUsersColActions,
        width: _colActionsWidth,
        alignment: Alignment.centerRight,
        cell: (user) => user.isAdmin
            ? const SizedBox.shrink()
            : _UserActionsBar(
                active: user.active,
                onEdit: () => context.push('/admin/users/${user.uid}/edit'),
                onToggleActive: () => _toggleActive(user),
                onDelete: () => _deleteAccount(user),
                compact: true,
              ),
      ),
    ];
  }

  /// Removes the login and the profile for good (Cloud Function
  /// `deleteUserAccount`); results, invoices and attendance stay as records.
  Future<void> _deleteAccount(AppUser user) async {
    final l = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.adminUsersDeleteTitle(user.isStudent
            ? user.staffLabel
            : user.displayNameIndonesian)),
        content: Text(l.adminUsersDeleteBody(user.email)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.adminUsersDeleteAccount),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ActiveFirebase.functions
          .httpsCallable('deleteUserAccount',
              options: HttpsCallableOptions(timeout: const Duration(minutes: 5)))
          .call({'uid': user.uid});
      messenger.showSnackBar(
        SnackBar(content: Text(l.adminUsersDeleted(user.email))),
      );
      _vm.reload();
    } on FirebaseFunctionsException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.message ?? l.adminUsersDeleteFailed),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _toggleActive(AppUser user) async {
    try {
      await _vm.toggleActive(user);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e)),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final l = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([_vm, _vm.pages]),
      builder: (context, _) {
        final users = _vm.visible((u) => _roleLabel(l, u));
        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(context, isWide, users),
            const SizedBox(height: 12),
            _roleTabs(l),
            if (_vm.counts.notIndexed > 0) ...[
              const SizedBox(height: 10),
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.usersNotIndexed(_vm.counts.notIndexed),
                        style: TextStyle(color: AppColors.error)),
                    FilledButton.icon(
                      onPressed: _vm.busy ? null : _rebuildSearch,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(l.orgRebuildUserSearch),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (!_vm.showsApproval) _selectionBar(l, users),
          ],
        );
        if (_vm.showsApproval) {
          return ListView(
            padding: EdgeInsets.all(isWide ? 32 : 20),
            children: [header, const _ApprovalUsers()],
          );
        }
        return PagedListBody<AppUser>(
          controller: _vm.pages,
          padding: EdgeInsets.all(isWide ? 32 : 20),
          header: header,
          emptyIcon: Icons.people_outline,
          emptyTitle: _vm.filter.search.trim().isEmpty ? l.adminUsersEmpty : l.adminUsersNoMatch,
          emptySubtitle: '',
          itemBuilder: (context, _) => const SizedBox.shrink(),
          body: AppDataTable<AppUser>(
            rows: users,
            columns: _buildColumns(context),
            sortColumnId: _vm.sortColumn.name,
            sortAscending: _vm.sortAscending,
            onSort: _vm.sortById,
            onRowTap: _openUser,
            rowKey: (user) => user.uid,
            selectedKeys: _vm.selected,
            onSelectionChanged: _vm.setSelected,
            mobileCardBuilder: (user) => _UserMobileCard(
              user: user,
              onOpen: user.isStudent ? () => _openUser(user) : null,
              roleLabel: _roleLabel(l, user),
              roleColor: _roleColor(user),
              joinedLabel: _joinedLabel(user),
              hskLabel: _hskLabel(user),
              onToggleActive: () => _toggleActive(user),
              onDelete: () => _deleteAccount(user),
              onEdit: () => context.push('/admin/users/${user.uid}/edit'),
            ),
          ),
        );
      },
    );
  }

  /// Build 9A session 2: the one-time index of the accounts made before.
  Future<void> _rebuildSearch() => _runBulk(() async {
        final n = await _vm.rebuildSearch();
        debugPrint('user search rebuilt: $n');
      }, context.l10n.orgRebuildUserSearch);

  /// The CSV follows the role, status and search, not the visible page.
  Future<void> _exportCsv() async {
    final l = context.l10n;
    final rows = await fetchRowsForExport(context, _vm.pages);
    if (rows == null || !mounted) return;
    await CsvExport.download(
      fileStem: 'users',
      header: _csvHeader(l),
      rows: [for (final u in rows) _csvRow(l, u)],
    );
  }

  Widget _toolbar(BuildContext context, bool isWide, List<AppUser> users) {
    final l = context.l10n;
    final exportButton = SizedBox(
      height: _toolbarFieldHeight,
      child: OutlinedButton.icon(
        onPressed: _exportCsv,
        icon: const Icon(Icons.download_outlined, size: 18),
        label: Text(l.tableToolsExportCsv),
      ),
    );

    final statusFilter = SizedBox(
      width: isWide ? 148 : null,
      height: _toolbarFieldHeight,
      child: _FilterDropdown<String?>(
        label: l.profileWidgetStatus,
        value: _vm.filter.status,
        items: _statusFilterOptions(l),
        onChanged: _vm.setStatus,
      ),
    );

    final newUserButton = SizedBox(
      height: _toolbarFieldHeight,
      child: FilledButton.icon(
        onPressed: () => context.push('/admin/users/new'),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        icon: const Icon(Icons.add, size: 18),
        label: Text(l.adminUsersNewUser),
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: SizedBox(
              height: _toolbarFieldHeight,
              child: _searchField(),
            ),
          ),
          const SizedBox(width: 12),
          statusFilter,
          const SizedBox(width: 12),
          exportButton,
          const SizedBox(width: 12),
          newUserButton,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SizedBox(
                height: _toolbarFieldHeight,
                child: _searchField(),
              ),
            ),
            const SizedBox(width: 12),
            newUserButton,
          ],
        ),
        const SizedBox(height: 12),
        statusFilter,
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: _toolbarFieldHeight,
                child: _SortDropdown(
                  sortColumn: _vm.sortColumn,
                  sortAscending: _vm.sortAscending,
                  onChanged: _vm.setSort,
                ),
              ),
            ),
            const SizedBox(width: 12),
            exportButton,
          ],
        ),
      ],
    );
  }

  Widget _searchField() {
    return TextField(
      controller: _searchController,
      // Search is a query: the view model waits for the typing to stop.
      onChanged: _vm.setSearch,
      decoration: InputDecoration(
        hintText: context.l10n.adminUsersSearchHint,
        prefixIcon: const Icon(Icons.search, size: 20),
        filled: true,
        fillColor: AppColors.card,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

extension on UserSortColumn {
  String label(AppLocalizations l) => switch (this) {
        UserSortColumn.name => l.adminUsersColName,
        UserSortColumn.role => l.adminUsersColRole,
        UserSortColumn.joined => l.attendanceJoined,
        UserSortColumn.status => l.profileWidgetStatus,
      };
}

class _SortDropdown extends StatelessWidget {
  const _SortDropdown({
    required this.sortColumn,
    required this.sortAscending,
    required this.onChanged,
  });

  final UserSortColumn sortColumn;
  final bool sortAscending;
  final void Function(UserSortColumn column, bool ascending) onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DropdownButtonFormField<String>(
      initialValue: '${sortColumn.name}_${sortAscending ? 'asc' : 'desc'}',
      decoration: InputDecoration(
        labelText: l.adminUsersSortBy,
        filled: true,
        fillColor: AppColors.card,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
      items: [
        for (final column in UserSortColumn.values) ...[
          DropdownMenuItem(
            value: '${column.name}_asc',
            child: Text('${column.label(l)} (A–Z)'),
          ),
          DropdownMenuItem(
            value: '${column.name}_desc',
            child: Text('${column.label(l)} (Z–A)'),
          ),
        ],
      ],
      onChanged: (value) {
        if (value == null) return;
        final parts = value.split('_');
        final ascending = parts.removeLast() == 'asc';
        final columnName = parts.join('_');
        final column = UserSortColumn.values.firstWhere(
          (item) => item.name == columnName,
        );
        onChanged(column, ascending);
      },
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.card,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
      items: items.entries
          .map(
            (entry) => DropdownMenuItem<T>(
              value: entry.key,
              child: Text(entry.value),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _UserNameCell extends StatelessWidget {
  const _UserNameCell({
    required this.user,
    required this.roleColor,
    this.detail,
  });

  final AppUser user;
  final Color roleColor;

  /// Linked parent or children, under the email.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppUserAvatar(
          initials: userInitials(user.displayNameIndonesian),
          photoUrl: user.photoUrl,
          size: 34,
          backgroundColor: roleColor,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _listName(user),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                user.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              if (detail != null)
                Text(
                  detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.teal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UserMobileCard extends StatelessWidget {
  const _UserMobileCard({
    required this.user,
    this.onOpen,
    required this.roleLabel,
    required this.roleColor,
    required this.joinedLabel,
    required this.hskLabel,
    required this.onToggleActive,
    required this.onDelete,
    required this.onEdit,
  });

  final AppUser user;

  /// Opens the student page; null for staff and parents.
  final VoidCallback? onOpen;
  final String roleLabel;
  final Color roleColor;
  final String joinedLabel;
  final String hskLabel;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppUserAvatar(
                initials: userInitials(user.displayNameIndonesian),
                photoUrl: user.photoUrl,
                size: 34,
                backgroundColor: roleColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _listName(user),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      user.email,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _RolePill(label: roleLabel, color: roleColor),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                joinedLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              if (user.isStudent) ...[
                Text(
                  ' · ',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                Text(
                  hskLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                user.active ? l.historyStatusActive : l.profileWidgetInactive,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      user.active ? AppColors.success : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (!user.isAdmin) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: _UserActionsBar(
                active: user.active,
                onEdit: onEdit,
                onToggleActive: onToggleActive,
                onDelete: onDelete,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _UserActionsBar extends StatelessWidget {
  const _UserActionsBar({
    required this.active,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
    this.compact = false,
  });

  final bool active;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _UserEditButton(onPressed: onEdit, compact: compact),
        const SizedBox(width: 4),
        // Review 2026-12-14: deactivate and delete are rare and serious, so
        // they sit behind a menu instead of on every row.
        PopupMenuButton<VoidCallback>(
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: Icon(Icons.more_vert, color: AppColors.textSecondary),
          onSelected: (run) => run(),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: onToggleActive,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(active
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline),
                title: Text(active
                    ? context.l10n.adminUsersDeactivate
                    : context.l10n.adminUsersActivate),
              ),
            ),
            PopupMenuItem(
              value: onDelete,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_forever_outlined, color: AppColors.error),
                title: Text(context.l10n.adminUsersDeleteAccount,
                    style: TextStyle(color: AppColors.error)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _UserEditButton extends StatelessWidget {
  const _UserEditButton({
    required this.onPressed,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Tooltip(
        message: context.l10n.adminUsersEditProfile,
        child: Material(
          color: AppColors.navy.withValues(alpha: 0.07),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: AppColors.navy.withValues(alpha: 0.14),
            ),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                Icons.edit_outlined,
                size: 17,
                color: AppColors.navy,
              ),
            ),
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.edit_outlined, size: 16),
      label: Text(context.l10n.adminUsersEdit),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        backgroundColor: AppColors.navy.withValues(alpha: 0.04),
        side: BorderSide(color: AppColors.navy.withValues(alpha: 0.18)),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Build 9A session 2: the Approval chip reads only the waiting and
/// rejected students and the teachers, not every account.
class _ApprovalUsers extends StatelessWidget {
  const _ApprovalUsers();

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();
    return StreamBuilder<List<AppUser>>(
      stream: PlacementService().watchRegistrations(),
      builder: (context, regs) => StreamBuilder<List<AppUser>>(
        stream: firestore.watchAllTeachers(),
        builder: (context, teachers) {
          if (!regs.hasData || !teachers.hasData) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return RegistrationApprovalView(
              users: [...regs.data!, ...teachers.data!]);
        },
      ),
    );
  }
}

/// Set level reached some students but not the ones in [names].
class _LevelNotSet implements Exception {
  const _LevelNotSet(this.names);
  final List<String> names;
}
