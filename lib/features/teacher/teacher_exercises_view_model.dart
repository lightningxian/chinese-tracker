import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/paging/date_range.dart';
import '../../core/paging/paged_controller.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../models/exercise_category.dart';
import '../../models/exercise_skill_category.dart';
import '../../services/firestore_service.dart';
import '../../services/list_pages_service.dart';
import '../../services/package_check.dart';

/// What the Exercises table asks the database for (Build 9 part 2: the
/// filters and the search are queries on the list fields the functions
/// keep, so a package not on page 1 is still found).
@immutable
class ExercisesFilter {
  const ExercisesFilter({
    this.level,
    this.skill,
    this.category,
    this.search = '',
  });

  final String? level;
  final ExerciseSkillCategory? skill;
  final ExerciseCategory? category;
  final String search;

  @override
  bool operator ==(Object other) =>
      other is ExercisesFilter &&
      other.level == level &&
      other.skill == skill &&
      other.category == category &&
      other.search == search;

  @override
  int get hashCode => Object.hash(level, skill, category, search);
}

/// One exercise with what the table needs next to it.
@immutable
class ExerciseListRow {
  const ExerciseListRow({
    required this.exercise,
    required this.category,
    required this.assignments,
    required this.completed,
    required this.nextDue,
    required this.overdue,
  });

  final Exercise exercise;

  /// Type of exercise from the bank; null when unknown.
  final ExerciseCategory? category;

  /// The exercise's assignments (one per student).
  final List<ExerciseAssignment> assignments;

  List<ExerciseAssignment> get assigned => assignments;

  /// How many of [assigned] have a result.
  final int completed;

  /// Earliest due date among students who have not finished yet.
  final DateTime? nextDue;

  /// Students past their due date without a result.
  final int overdue;
}

/// Everything the Exercises tab reads and writes.
abstract class ExercisesSource {
  /// Packages newest first, with the stored `listCategory` of each.
  PageSource<(Exercise, String?)> page(DateRangeSel range, ExercisesFilter f);

  /// The assignments of the packages on one page, by exercise id.
  Future<Map<String, List<ExerciseAssignment>>> assignmentsFor(
      List<String> exerciseIds);

  /// Packages without the list fields yet.
  Future<int> notIndexed();
  Future<void> rebuildListIndexes();
  Future<void> setPublished(List<String> ids, bool published);
  Future<void> delete(String id);

  /// What these packages still miss before students may open them.
  Future<List<PackageProblem>> problemsOf(List<Exercise> exercises);
}

class FirebaseExercisesSource implements ExercisesSource {
  FirebaseExercisesSource(this._firestore)
      : _lists = ListPagesService(_firestore);

  final FirestoreService _firestore;
  final ListPagesService _lists;

  @override
  PageSource<(Exercise, String?)> page(DateRangeSel range, ExercisesFilter f) =>
      FirestorePageSource(
        _lists.packageQuery(
          range,
          level: f.level,
          skill: f.skill?.value,
          category: f.category?.value,
          search: f.search,
        ),
        (DocumentSnapshot<Map<String, dynamic>> d) => (
          Exercise.fromFirestore(d),
          d.data()?['listCategory'] as String?,
        ),
      );

  @override
  Future<Map<String, List<ExerciseAssignment>>> assignmentsFor(
          List<String> exerciseIds) =>
      _lists.assignmentsFor(exerciseIds);

  @override
  Future<int> notIndexed() => _lists.packagesNotIndexed();

  @override
  Future<void> rebuildListIndexes() => _lists.rebuildListIndexes();

  @override
  Future<void> setPublished(List<String> ids, bool published) =>
      _firestore.setExercisesPublished(ids, published);

  @override
  Future<void> delete(String id) => _firestore.deleteExercise(id);

  @override
  Future<List<PackageProblem>> problemsOf(List<Exercise> exercises) =>
      packageProblems(
        bankSheets: [for (final e in exercises) ...e.bankSheets],
        bankQuestionIds: [for (final e in exercises) ...e.bankQuestionIds],
        source: FirestorePackageCheckSource(service: _firestore),
      );
}

/// Admin / teacher → Exercises. The table is read a page at a time; a
/// column click sorts the page on screen; ticked rows take bulk publish,
/// draft and delete.
class TeacherExercisesViewModel extends ChangeNotifier {
  TeacherExercisesViewModel(
    this._source, {
    this.searchDelay = const Duration(milliseconds: 350),
    bool autoLoad = true,
  }) {
    pages = PagedController<ExerciseListRow>(
      range: const DateRangeSel.all(),
      autoLoad: autoLoad,
      build: (range) => MappedPageSource<(Exercise, String?), ExerciseListRow>(
        _source.page(range, filter),
        _rowsOf,
      ),
    );
    notIndexed = autoLoad ? _source.notIndexed() : Future.value(0);
  }

  final ExercisesSource _source;
  final Duration searchDelay;
  late final PagedController<ExerciseListRow> pages;
  late Future<int> notIndexed;
  Timer? _searchTimer;
  bool _disposed = false;

  ExercisesFilter filter = const ExercisesFilter();
  String? sortColumnId;
  bool sortAscending = true;

  /// Exercise ids ticked in the table.
  Set<String> selected = {};
  bool busy = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    pages.dispose();
    super.dispose();
  }

  // ── filters ──

  /// Back to page 1 with no ticks (after a filter or the data changed).
  void reload() {
    selected = {};
    _notify();
    pages.reload();
  }

  /// Search is a query: wait for the typing to stop.
  void setSearch(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(searchDelay, () {
      final term = text.trim();
      if (filter.search == term) return;
      filter = ExercisesFilter(
        level: filter.level,
        skill: filter.skill,
        category: filter.category,
        search: term,
      );
      reload();
    });
  }

  void setLevel(String? level) {
    filter = ExercisesFilter(
        level: level,
        skill: filter.skill,
        category: filter.category,
        search: filter.search);
    reload();
  }

  void setSkill(ExerciseSkillCategory? skill) {
    filter = ExercisesFilter(
        level: filter.level,
        skill: skill,
        category: filter.category,
        search: filter.search);
    reload();
  }

  void setCategory(ExerciseCategory? category) {
    filter = ExercisesFilter(
        level: filter.level,
        skill: filter.skill,
        category: category,
        search: filter.search);
    reload();
  }

  void setRange(DateRangeSel range) {
    selected = {};
    _notify();
    pages.setRange(range);
  }

  // ── rows ──

  /// Type of exercise of a package, from the stored list field (the first
  /// worksheet's type; "unknown" when its worksheets were deleted).
  static ExerciseCategory? categoryOf(Exercise exercise, String? stored) {
    if (!exercise.isPackage) return ExerciseCategory.exercise;
    if (stored == null || stored == 'unknown') return null;
    return ExerciseCategory.fromValue(stored);
  }

  /// One page of exercises with their assignment counts (the `done` stamp
  /// on each assignment says whether the student has a result).
  Future<List<ExerciseListRow>> _rowsOf(List<(Exercise, String?)> page) async {
    final byExercise =
        await _source.assignmentsFor([for (final p in page) p.$1.id]);
    return [
      for (final (exercise, stored) in page)
        rowOf(exercise, categoryOf(exercise, stored),
            byExercise[exercise.id] ?? const []),
    ];
  }

  static ExerciseListRow rowOf(Exercise exercise, ExerciseCategory? category,
      List<ExerciseAssignment> assignments) {
    DateTime? nextDue;
    var overdue = 0;
    var completed = 0;
    for (final a in assignments) {
      if (a.done == true) {
        completed++;
        continue;
      }
      final due = a.dueDate;
      if (due == null) continue;
      if (a.isOverdue) overdue++;
      if (nextDue == null || due.isBefore(nextDue)) nextDue = due;
    }
    return ExerciseListRow(
      exercise: exercise,
      category: category,
      assignments: assignments,
      completed: completed,
      nextDue: nextDue,
      overdue: overdue,
    );
  }

  // ── sorting ──

  void sortBy(String columnId) {
    if (sortColumnId == columnId) {
      sortAscending = !sortAscending;
    } else {
      sortColumnId = columnId;
      sortAscending = true;
    }
    _notify();
  }

  /// The page on screen in the order of the clicked column.
  List<ExerciseListRow> get rows =>
      sortRows(pages.items, sortColumnId, sortAscending);

  static List<ExerciseListRow> sortRows(
      List<ExerciseListRow> page, String? col, bool ascending) {
    final rows = [...page];
    if (col == null) return rows;
    rows.sort((a, b) {
      final cmp = switch (col) {
        'title' => a.exercise.title
            .toLowerCase()
            .compareTo(b.exercise.title.toLowerCase()),
        'category' =>
          (a.category?.index ?? 99).compareTo(b.category?.index ?? 99),
        'level' => (a.exercise.level ?? '').compareTo(b.exercise.level ?? ''),
        'skill' => a.exercise.skillCategory.index
            .compareTo(b.exercise.skillCategory.index),
        'done' => a.assigned.length == b.assigned.length
            ? a.completed.compareTo(b.completed)
            : a.assigned.length.compareTo(b.assigned.length),
        // No due date sorts last whichever way the arrow points.
        'due' => a.nextDue == null && b.nextDue == null
            ? 0
            : a.nextDue == null
                ? (ascending ? 1 : -1)
                : b.nextDue == null
                    ? (ascending ? -1 : 1)
                    : a.nextDue!.compareTo(b.nextDue!),
        'status' => (a.exercise.isPublished ? 1 : 0)
            .compareTo(b.exercise.isPublished ? 1 : 0),
        _ => 0,
      };
      return ascending ? cmp : -cmp;
    });
    return rows;
  }

  // ── selection and bulk actions ──

  void setSelected(Set<String> keys) {
    selected = keys;
    _notify();
  }

  void clearSelection() => setSelected({});

  /// Ticked rows still in the table that [canEdit] allows (a deleted or
  /// filtered-out exercise keeps its id in [selected] until Clear).
  List<ExerciseListRow> selectedRows(List<ExerciseListRow> rows,
          {bool Function(Exercise)? canEdit}) =>
      [
        for (final r in rows)
          if (selected.contains(r.exercise.id) &&
              (canEdit == null || canEdit(r.exercise)))
            r,
      ];

  /// Runs [action] on the ids of [rows], then clears the ticks and reads
  /// the page again. Errors are passed on for the screen to show.
  Future<void> _runBulk(List<ExerciseListRow> rows,
      Future<void> Function(List<String> ids) action) async {
    final ids = [for (final r in rows) r.exercise.id];
    if (ids.isEmpty) return;
    busy = true;
    _notify();
    try {
      await action(ids);
      selected = {};
      pages.refresh();
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Publishing is refused while a package misses answers or a recording:
  /// the problems come back and nothing is written (owner 2026-12-22).
  Future<List<PackageProblem>> bulkPublish(
      List<ExerciseListRow> rows, bool published) async {
    if (published) {
      busy = true;
      _notify();
      try {
        final problems =
            await _source.problemsOf([for (final r in rows) r.exercise]);
        if (problems.isNotEmpty) return problems;
      } finally {
        busy = false;
        _notify();
      }
    }
    await _runBulk(rows, (ids) => _source.setPublished(ids, published));
    return const [];
  }

  Future<void> bulkDelete(List<ExerciseListRow> rows) =>
      _runBulk(rows, (ids) async {
        for (final id in ids) {
          await _source.delete(id);
        }
      });

  Future<void> deleteOne(Exercise exercise) async {
    await _source.delete(exercise.id);
    selected = {...selected}..remove(exercise.id);
    pages.refresh();
  }

  /// Admin: builds the list fields, then counts again and reads page 1.
  Future<void> rebuildIndexes() async {
    await _source.rebuildListIndexes();
    if (_disposed) return;
    notIndexed = _source.notIndexed();
    _notify();
    pages.reload();
  }
}
