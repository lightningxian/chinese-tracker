import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/exercise_authoring_platform.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_data_table.dart';
import '../../core/widgets/list_index_banner.dart';
import '../../core/widgets/paging_bars.dart';
import '../../core/widgets/table_tools.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_exercises.dart';
import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../models/exercise_category.dart';
import '../../models/exercise_skill_category.dart';
import '../../models/exercise_type.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../core/widgets/exercise_category_chip.dart';
import 'exercise_assign_dialog.dart';
import 'package_problems.dart';
import 'teacher_exercises_view_model.dart';
import '../../core/utils/load_errors.dart';

/// Admin / teacher list of exercises as a table: one row per exercise with
/// its type of exercise (read from the worksheets inside it), level, skill,
/// how many students it is assigned to, how many of them finished, the next
/// due date with an overdue count, and the actions (Assign, Edit, Delete).
/// Filters: search text, type of exercise, HSK level, skill. Rows can be
/// ticked for bulk publish / unpublish / delete, and the table exports to
/// CSV. Below the mobile breakpoint the rows become cards.
class TeacherExercisesTab extends StatefulWidget {
  const TeacherExercisesTab({super.key});

  @override
  State<TeacherExercisesTab> createState() => _TeacherExercisesTabState();
}

class _TeacherExercisesTabState extends State<TeacherExercisesTab> {
  // Build 9 part 2: packages are read a page at a time (newest first, in
  // the date range); filters and search are queries on the list fields the
  // functions keep, and each page reads only its own assignments.
  late final TeacherExercisesViewModel _vm = TeacherExercisesViewModel(
      FirebaseExercisesSource(context.read<FirestoreService>()));

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  String get _base => GoRouterState.of(context).uri.path.startsWith('/admin')
      ? '/admin'
      : '/teacher';

  // A getter, not a static final: the locale is read when it is built.
  static DateFormat get _dueFormat => DateFormat('d MMM yyyy');

  static List<Object?> _csvRow(AppLocalizations l, ExerciseListRow row) => [
        row.exercise.title,
        row.category?.localized(l) ?? '',
        row.exercise.level ?? '',
        row.exercise.skillCategory.localized(l),
        _contentsLabel(l, row.exercise),
        row.assigned.length,
        row.completed,
        row.nextDue == null ? '' : _dueFormat.format(row.nextDue!),
        row.overdue,
        row.exercise.isPublished ? l.teacherExPublished : l.teacherExDraft,
      ];

  static List<String> _csvHeader(AppLocalizations l) => [
        l.teacherExExercise,
        l.bankFiltersTypeOfExercise,
        l.bankFiltersLevel,
        l.bankEditorSkill,
        l.teacherExContents,
        l.teacherExStudents,
        l.teacherExDone,
        l.teacherExNextDue,
        l.exerciseCardStatusOverdue,
        l.teacherExStatus,
      ];

  Future<void> _runBulk(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _bulkPublish(List<ExerciseListRow> rows, bool published) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final problems = await _vm.bulkPublish(rows, published);
      if (!mounted) return;
      if (problems.isNotEmpty) {
        await showPackageProblems(
          context,
          problems: problems,
          ownerId: AppConstants.contentTeacherId(
              context.read<AuthService>().appUser!),
        );
        return;
      }
      messenger.showSnackBar(SnackBar(
        content: Text(published
            ? l.teacherExBulkPublished(rows.length)
            : l.teacherExBulkDraft(rows.length)),
      ));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _bulkDelete(List<ExerciseListRow> rows) async {
    final l = context.l10n;
    final n = rows.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.teacherExDeleteCountTitle(n)),
        content: Text(l.teacherExDeleteBulkBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.bankDelete),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _runBulk(() => _vm.bulkDelete(rows), l.teacherExBulkDeleted(n));
  }

  /// Admins edit every exercise; a teacher only the packages they created.
  bool _canEdit(AppUser? user, Exercise exercise) =>
      ExerciseAuthoringPlatform.canEditExercise(user, exercise);

  Widget _selectionBar(bool canManage, List<ExerciseListRow> rows) {
    final l = context.l10n;
    final user = context.read<AuthService>().appUser;
    // Bulk actions only touch the rows this user may change.
    final picked =
        _vm.selectedRows(rows, canEdit: (e) => _canEdit(user, e));
    return Padding(
      padding: EdgeInsets.zero,
      child: TableSelectionBar(
        count: picked.length,
        noun: l.teacherExSelected,
        onClear: _vm.clearSelection,
        actions: [
          if (canManage) ...[
            SelectionActionButton(
              label: l.teacherExPublish,
              icon: Icons.visibility_outlined,
              onPressed: _vm.busy ? null : () => _bulkPublish(picked, true),
            ),
            SelectionActionButton(
              label: l.teacherExSetToDraft,
              icon: Icons.visibility_off_outlined,
              onPressed: _vm.busy ? null : () => _bulkPublish(picked, false),
            ),
            SelectionActionButton(
              label: l.bankDelete,
              icon: Icons.delete_outline,
              destructive: true,
              onPressed: _vm.busy ? null : () => _bulkDelete(picked),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildManageBanner(AppUser? user) {
    if (ExerciseAuthoringPlatform.canManageExercises(user)) {
      return const SizedBox.shrink();
    }

    final l = context.l10n;
    final isTeacherOnWeb =
        user?.isTeacher == true && ExerciseAuthoringPlatform.isWeb;
    final message = !ExerciseAuthoringPlatform.isWeb
        ? l.teacherExAuthoringUnsupported
        : isTeacherOnWeb
            ? l.teacherExAuthoringReadOnly
            : l.teacherExAuthoringAdminOnly;
    final title =
        isTeacherOnWeb ? l.teacherExViewOnly : l.teacherExAdminRequired;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isTeacherOnWeb
                  ? Icons.visibility_outlined
                  : ExerciseAuthoringPlatform.isWeb
                      ? Icons.admin_panel_settings_outlined
                      : Icons.laptop_mac_outlined,
              color: AppColors.navy,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Exercise exercise) async {
    final l = context.l10n;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.teacherExDeleteTitle),
        content: Text(l.teacherExDeleteBody(exercise.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.bankDelete),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _vm.deleteOne(exercise);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.teacherExDeleted)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyError(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// The editor (it can assign too), then the page on screen again.
  Future<void> _openEditor(String address, {Object? extra}) async {
    await context.push(address, extra: extra);
    if (mounted) unawaited(_vm.pages.refresh());
  }

  Future<void> _edit(Exercise exercise) => _openEditor(
      '$_base/exercise/${exercise.id}/edit',
      extra: exercise);

  Future<void> _assign(Exercise exercise) async {
    final saved = await showExerciseAssignDialog(context, exercise: exercise);
    if (saved && mounted) unawaited(_vm.pages.refresh());
  }

  void _showResults(Exercise exercise) =>
      context.push('$_base/exercise/${exercise.id}/results');

  /// "3 worksheets · 1 question" for a package, "Multiple choice · 7
  /// questions" otherwise.
  static String _contentsLabel(AppLocalizations l, Exercise exercise) {
    if (exercise.isPackage) {
      final n = exercise.bankSheets.length;
      final q = exercise.bankQuestionIds.length;
      return [
        if (n > 0) l.exerciseCardWorksheets(n),
        if (q > 0) l.teacherExSingleQuestions(q),
      ].join(' · ');
    }
    final n = exercise.questions.length;
    final unit = exercise.type == ExerciseType.composeSentences
        ? l.teacherExSentences(n)
        : l.bankTextQuestionCount(n);
    return '${exercise.type.localized(l)} · $unit';
  }

  /// Same height as the Users toolbar.
  static const _fieldHeight = 48.0;

  InputDecoration _fieldDeco({String? label, String? hint, Widget? prefix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefix,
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
      );

  /// Owner 2026-12-07: laid out like the Users page: search and the page
  /// buttons on the first line, the filters under it, full width.
  Widget _toolbar(bool canManage, List<ExerciseListRow> rows, bool isWide) {
    final l = context.l10n;
    final search = SizedBox(
      height: _fieldHeight,
      child: TextField(
        decoration: _fieldDeco(
          hint: l.teacherExSearchExercises,
          prefix: const Icon(Icons.search, size: 20),
        ),
        onChanged: _vm.setSearch,
      ),
    );
    final category = SizedBox(
      width: isWide ? 200 : null,
      height: _fieldHeight,
      child: DropdownButtonFormField<ExerciseCategory?>(
        initialValue: _vm.filter.category,
        isExpanded: true,
        decoration: _fieldDeco(label: l.bankFiltersTypeOfExercise),
        items: [
          DropdownMenuItem(value: null, child: Text(l.bankFiltersAll)),
          for (final c in ExerciseCategory.choices(_vm.filter.category))
            DropdownMenuItem(value: c, child: Text(c.localized(l))),
        ],
        onChanged: _vm.setCategory,
      ),
    );
    final level = SizedBox(
      width: isWide ? 130 : null,
      height: _fieldHeight,
      child: DropdownButtonFormField<String?>(
        initialValue: _vm.filter.level,
        isExpanded: true,
        decoration: _fieldDeco(label: l.bankFiltersLevel),
        items: [
          DropdownMenuItem(value: null, child: Text(l.bankFiltersAll)),
          for (final level in AppConstants.hskLevels)
            DropdownMenuItem(value: level, child: Text(level)),
        ],
        onChanged: _vm.setLevel,
      ),
    );
    final skill = SizedBox(
      width: isWide ? 190 : null,
      height: _fieldHeight,
      child: DropdownButtonFormField<ExerciseSkillCategory?>(
        initialValue: _vm.filter.skill,
        isExpanded: true,
        decoration: _fieldDeco(label: l.bankEditorSkill),
        items: [
          DropdownMenuItem(value: null, child: Text(l.bankFiltersAll)),
          for (final c in ExerciseSkillCategory.values)
            DropdownMenuItem(value: c, child: Text(c.localized(l))),
        ],
        onChanged: _vm.setSkill,
      ),
    );
    final export = SizedBox(
      height: _fieldHeight,
      child: ExportCsvButton(
        fileStem: 'exercises',
        label: l.teacherExExportCsv,
        header: _csvHeader(l),
        // Build 9: the export follows the filters and the date range,
        // read in batches (up to 5,000 rows), not the page on screen.
        rows: () async {
          final all = await fetchRowsForExport(context, _vm.pages);
          return [for (final r in all ?? const <ExerciseListRow>[]) _csvRow(l, r)];
        },
      ),
    );
    final bank = SizedBox(
      height: _fieldHeight,
      child: OutlinedButton.icon(
        onPressed: () => context.push('$_base/question-bank'),
        icon: const Icon(Icons.inventory_2_outlined, size: 18),
        label: Text(l.bankTitle),
      ),
    );
    final create = SizedBox(
      height: _fieldHeight,
      child: FilledButton.icon(
        onPressed: () => _openEditor('$_base/exercise/new'),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        icon: const Icon(Icons.add, size: 18),
        label: Text(l.teacherExNewExercise),
      ),
    );

    if (isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 12),
              export,
              if (canManage) ...[
                const SizedBox(width: 12),
                bank,
                const SizedBox(width: 12),
                create,
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              category,
              const SizedBox(width: 12),
              level,
              const SizedBox(width: 12),
              skill,
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: search),
            if (canManage) ...[const SizedBox(width: 12), create],
          ],
        ),
        const SizedBox(height: 12),
        category,
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: level),
            const SizedBox(width: 12),
            Expanded(child: skill),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [export, if (canManage) bank],
        ),
      ],
    );
  }

  List<AppTableColumn<ExerciseListRow>> _columns({
    required bool canManage,
    required AppUser? user,
  }) {
    final l = context.l10n;
    return [
      AppTableColumn(
        id: 'title',
        label: l.teacherExExercise,
        flex: 3,
        sortable: true,
        cell: (row) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.exercise.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.question.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              [
                row.exercise.isPackage
                    ? l.teacherExFromBank
                    : l.teacherExOldFormat,
                _contentsLabel(l, row.exercise),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      AppTableColumn(
        id: 'category',
        label: l.bankImportType,
        width: 112,
        sortable: true,
        cell: (row) => row.category == null
            ? const Text('—')
            : ExerciseCategoryChip(category: row.category!),
      ),
      AppTableColumn(
        id: 'level',
        label: l.bankFiltersLevel,
        width: 58,
        sortable: true,
        cell: (row) => Text(row.exercise.level ?? '—'),
      ),
      AppTableColumn(
        id: 'skill',
        label: l.bankEditorSkill,
        width: 100,
        sortable: true,
        cell: (row) => Text(
          row.exercise.skillCategory.localized(l),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      // "3/6" = students finished / students assigned; click for the results.
      AppTableColumn(
        id: 'done',
        label: l.teacherExDone,
        width: 76,
        sortable: true,
        alignment: Alignment.centerRight,
        cell: (row) => !row.exercise.isPublished && row.completed == 0
            ? const Text('—')
            : row.assigned.isEmpty
                ? Text(l.teacherExNone)
                : Tooltip(
                    message: l.teacherExStudentsFinished(
                      row.completed,
                      row.assigned.length,
                    ),
                    child: TextButton(
                      onPressed: () => _showResults(row.exercise),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text('${row.completed}/${row.assigned.length}'),
                    ),
                  ),
      ),
      AppTableColumn(
        id: 'due',
        label: l.teacherExDue,
        width: 92,
        sortable: true,
        cell: (row) => _DueCell(row: row),
      ),
      AppTableColumn(
        id: 'status',
        label: l.teacherExStatus,
        width: 88,
        sortable: true,
        cell: (row) => _StatusChip(published: row.exercise.isPublished),
      ),
      AppTableColumn(
        id: 'actions',
        label: l.bankActions,
        width: canManage ? 190 : 100,
        cell: (row) => _RowActions(
          row: row,
          canManage: _canEdit(user, row.exercise),
          onAssign: () => _assign(row.exercise),
          onEdit: () => _edit(row.exercise),
          onDelete: () => _confirmDelete(row.exercise),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final user = context.watch<AuthService>().appUser;
    final canManage = ExerciseAuthoringPlatform.canManageExercises(user);
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    return ListenableBuilder(
      listenable: Listenable.merge([_vm, _vm.pages]),
      builder: (context, _) {
        final rows = _vm.rows;
        return Column(
          children: [
            _buildManageBanner(user),
            ListIndexBanner(
              notIndexed: _vm.notIndexed,
              isAdmin: user?.isAdmin == true,
              onRebuild: _vm.rebuildIndexes,
            ),
            Expanded(
              child: PagedListBody<ExerciseListRow>(
                controller: _vm.pages,
                padding: EdgeInsets.fromLTRB(
                    isWide ? 32 : 20, isWide ? 32 : 20, isWide ? 32 : 20, 80),
                // Owner 2026-12-07: the table stays on screen when empty.
                bodyShowsEmpty: true,
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _toolbar(canManage, rows, isWide),
                    const SizedBox(height: 12),
                    DateRangeBar(
                      value: _vm.pages.range,
                      onChanged: _vm.setRange,
                    ),
                    _selectionBar(canManage, rows),
                  ],
                ),
                emptyIcon: Icons.fitness_center_outlined,
                emptyTitle: l.teacherExNoExercisesTitle,
                emptySubtitle: canManage
                    ? l.teacherExNoExercisesSubtitle
                    : l.teacherExNoExercisesSubtitleReadOnly,
                itemBuilder: (_, __) => const SizedBox.shrink(),
                body: AppDataTable<ExerciseListRow>(
                  rows: rows,
                  empty: _vm.pages.loading
                      ? null
                      : EmptyState(
                          icon: Icons.fitness_center_outlined,
                          title: l.teacherExNoExercisesTitle,
                          subtitle: canManage
                              ? l.teacherExNoExercisesSubtitle
                              : l.teacherExNoExercisesSubtitleReadOnly,
                        ),
                  sortColumnId: _vm.sortColumnId,
                  sortAscending: _vm.sortAscending,
                  onSort: _vm.sortBy,
                  rowKey: (row) => row.exercise.id,
                  selectedKeys: _vm.selected,
                  onSelectionChanged: _vm.setSelected,
                  onRowTap: canManage
                      ? (row) {
                          if (_canEdit(user, row.exercise)) {
                            _edit(row.exercise);
                          }
                        }
                      : null,
                  columns: _columns(canManage: canManage, user: user),
                  mobileCardBuilder: (row) => _ExerciseMobileCard(
                    row: row,
                    contents: _contentsLabel(l, row.exercise),
                    canManage: _canEdit(user, row.exercise),
                    onResults: row.assigned.isEmpty
                        ? null
                        : () => _showResults(row.exercise),
                    onAssign: () => _assign(row.exercise),
                    onEdit: () => _edit(row.exercise),
                    onDelete: () => _confirmDelete(row.exercise),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Next due date, red with the count when students are late.
class _DueCell extends StatelessWidget {
  const _DueCell({required this.row});
  final ExerciseListRow row;

  @override
  Widget build(BuildContext context) {
    final due = row.nextDue;
    if (due == null) return const Text('—');
    final late = row.overdue > 0;
    final color = late ? AppColors.error : AppColors.textPrimary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat('d MMM').format(due),
          style: TextStyle(
            color: color,
            fontWeight: late ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        if (late)
          Text(
            context.l10n.exerciseCardOverdueCount(row.overdue),
            style: TextStyle(
              fontSize: 11,
              color: AppColors.error,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.published});
  final bool published;

  @override
  Widget build(BuildContext context) {
    final color = published ? AppColors.success : AppColors.textSecondary;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          published
              ? context.l10n.teacherExPublished
              : context.l10n.teacherExDraft,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

/// Assign (published only) as a labelled button; Edit and Delete (admins on
/// web) as icon buttons so the row fits a laptop screen without scrolling.
class _RowActions extends StatelessWidget {
  const _RowActions({
    required this.row,
    required this.canManage,
    required this.onAssign,
    required this.onEdit,
    required this.onDelete,
  });

  final ExerciseListRow row;
  final bool canManage;
  final VoidCallback onAssign;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (row.exercise.isPublished)
          FilledButton.icon(
            onPressed: onAssign,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 36),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.assignment_ind_outlined, size: 18),
            label: Text(l.teacherExAssign),
          ),
        if (canManage) ...[
          const SizedBox(width: 8),
          _IconAction(
            icon: Icons.edit_outlined,
            tooltip: l.bankEdit,
            color: AppColors.navy,
            onPressed: onEdit,
          ),
          const SizedBox(width: 8),
          _IconAction(
            icon: Icons.delete_outline,
            tooltip: l.bankDelete,
            color: AppColors.error,
            onPressed: onDelete,
          ),
        ],
      ],
    );
  }
}

/// 36×36 outlined icon button with a tooltip.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: color.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}

/// Narrow screens: the same row as a card.
class _ExerciseMobileCard extends StatelessWidget {
  const _ExerciseMobileCard({
    required this.row,
    required this.contents,
    required this.canManage,
    required this.onResults,
    required this.onAssign,
    required this.onEdit,
    required this.onDelete,
  });

  final ExerciseListRow row;
  final String contents;
  final bool canManage;
  final VoidCallback? onResults;
  final VoidCallback onAssign;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final e = row.exercise;
    final access = !e.isPublished
        ? l.teacherExDraftHidden
        : row.assigned.isEmpty
            ? l.teacherExNotAssigned
            : l.teacherExStudentsDone(row.completed, row.assigned.length);
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onResults,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.question.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _StatusChip(published: e.isPublished),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (row.category != null) row.category!.localized(l),
              e.level ?? '—',
              e.skillCategory.localized(l),
              contents,
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          Text(
            [
              access,
              if (row.nextDue != null)
                l.teacherExDueLower(DateFormat('d MMM').format(row.nextDue!)),
              if (row.overdue > 0) l.exerciseCardOverdueCount(row.overdue),
            ].join(' · '),
            style: TextStyle(
              fontSize: 12,
              color:
                  row.overdue > 0 ? AppColors.error : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (e.isPublished)
                FilledButton.icon(
                  onPressed: onAssign,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.assignment_ind_outlined, size: 18),
                  label: Text(l.teacherExAssign),
                ),
              if (canManage) ...[
                OutlinedButton.icon(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(l.bankEdit),
                ),
                OutlinedButton.icon(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: BorderSide(color: AppColors.error),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(l.bankDelete),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
