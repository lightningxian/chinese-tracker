// Review 2026-12-10: the teacher / admin Exercises table rules, tested
// without Firebase through TeacherExercisesViewModel and a fake source.
import 'package:chinese_tracker/core/paging/date_range.dart';
import 'package:chinese_tracker/core/paging/paged_controller.dart';
import 'package:chinese_tracker/features/teacher/teacher_exercises_view_model.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_assignment.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_skill_category.dart';
import 'package:chinese_tracker/services/package_check.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _ex(String id, String title,
        {String? level,
        bool published = true,
        ExerciseSkillCategory skill = ExerciseSkillCategory.reading}) =>
    Exercise(
      id: id,
      title: title,
      instructions: '',
      teacherId: 't1',
      questions: const [],
      order: 0,
      level: level,
      skillCategory: skill,
      isPublished: published,
      bankSheets: const ['sheet'],
    );

ExerciseAssignment _as(String ex, String student,
        {DateTime? due, bool? done}) =>
    ExerciseAssignment(
      id: '${ex}_$student',
      exerciseId: ex,
      studentId: student,
      teacherId: 't1',
      dueDate: due,
      done: done,
    );

class _FakeSource implements ExercisesSource {
  _FakeSource(this.items, this.assignments);

  final List<(Exercise, String?)> items;
  final Map<String, List<ExerciseAssignment>> assignments;
  final filters = <ExercisesFilter>[];
  final published = <(List<String>, bool)>[];
  final deleted = <String>[];
  int rebuilds = 0;
  int notIndexedCalls = 0;
  Object? failWith;

  @override
  PageSource<(Exercise, String?)> page(DateRangeSel range, ExercisesFilter f) {
    filters.add(f);
    return ListPageSource([
      for (final p in items)
        if ((f.level == null || p.$1.level == f.level) &&
            (f.skill == null || p.$1.skillCategory == f.skill) &&
            p.$1.title.toLowerCase().contains(f.search.toLowerCase()))
          p,
    ]);
  }

  @override
  Future<Map<String, List<ExerciseAssignment>>> assignmentsFor(
          List<String> ids) async =>
      {for (final id in ids) id: assignments[id] ?? const []};

  @override
  Future<int> notIndexed() async {
    notIndexedCalls++;
    return 0;
  }

  @override
  Future<void> rebuildListIndexes() async => rebuilds++;

  @override
  Future<void> setPublished(List<String> ids, bool value) async {
    if (failWith != null) throw failWith!;
    published.add((ids, value));
  }

  @override
  Future<void> delete(String id) async => deleted.add(id);

  List<PackageProblem> problems = const [];

  @override
  Future<List<PackageProblem>> problemsOf(List<Exercise> exercises) async =>
      problems;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1));
  final nextWeek = now.add(const Duration(days: 7));
  final in3 = now.add(const Duration(days: 3));

  _FakeSource source() => _FakeSource(
        [
          (_ex('e1', 'Bravo', level: 'HSK 2'), 'quiz'),
          (_ex('e2', 'alpha', level: 'HSK 1', published: false), 'unknown'),
          (_ex('e3', 'Charlie', level: 'HSK 1',
              skill: ExerciseSkillCategory.listening), null),
        ],
        {
          'e1': [
            _as('e1', 's1', due: nextWeek),
            _as('e1', 's2', due: yesterday),
            _as('e1', 's3', due: in3, done: true),
          ],
          'e2': [_as('e2', 's1', due: in3)],
        },
      );

  test('rows carry counts: done, earliest open due date, overdue', () async {
    final vm = TeacherExercisesViewModel(source());
    await _settle();
    final e1 = vm.rows.firstWhere((r) => r.exercise.id == 'e1');
    expect(e1.assigned.length, 3);
    expect(e1.completed, 1);
    expect(e1.overdue, 1);
    // The finished student's due date (in 3 days) is ignored.
    expect(e1.nextDue, yesterday);
    final e3 = vm.rows.firstWhere((r) => r.exercise.id == 'e3');
    expect(e3.assigned, isEmpty);
    expect(e3.nextDue, isNull);
    vm.dispose();
  });

  test('type of exercise from the stored list field', () {
    final pkg = _ex('p', 'P');
    expect(TeacherExercisesViewModel.categoryOf(pkg, 'quiz'),
        ExerciseCategory.quiz);
    expect(TeacherExercisesViewModel.categoryOf(pkg, 'unknown'), isNull);
    expect(TeacherExercisesViewModel.categoryOf(pkg, null), isNull);
    const legacy = Exercise(
        id: 'l', title: 'L', instructions: '', teacherId: 't',
        questions: [], order: 0);
    expect(TeacherExercisesViewModel.categoryOf(legacy, null),
        ExerciseCategory.exercise);
  });

  test('sorting by a column, and again to flip it', () async {
    final vm = TeacherExercisesViewModel(source());
    await _settle();
    List<String> ids() => [for (final r in vm.rows) r.exercise.id];
    vm.sortBy('title');
    expect(ids(), ['e2', 'e1', 'e3']); // case does not matter
    vm.sortBy('title');
    expect(ids(), ['e3', 'e1', 'e2']);
    vm.sortBy('status');
    expect(ids().first, 'e2'); // drafts first
    vm.dispose();
  });

  test('no due date sorts last both ways', () async {
    final vm = TeacherExercisesViewModel(source());
    await _settle();
    vm.sortBy('due');
    expect(vm.rows.last.exercise.id, 'e3');
    vm.sortBy('due');
    expect(vm.rows.last.exercise.id, 'e3');
    expect(vm.rows.first.exercise.id, 'e2'); // in 3 days after yesterday
    vm.dispose();
  });

  test('filters go to the query and clear the ticks', () async {
    final src = source();
    final vm = TeacherExercisesViewModel(src);
    await _settle();
    vm.setSelected({'e1'});
    vm.setLevel('HSK 1');
    await _settle();
    expect(vm.selected, isEmpty);
    expect(src.filters.last.level, 'HSK 1');
    expect([for (final r in vm.rows) r.exercise.id]..sort(), ['e2', 'e3']);
    vm.setSkill(ExerciseSkillCategory.listening);
    await _settle();
    expect(src.filters.last.level, 'HSK 1'); // kept
    expect([for (final r in vm.rows) r.exercise.id], ['e3']);
    vm.dispose();
  });

  test('search waits for typing to stop and ignores spaces', () async {
    final src = source();
    final vm = TeacherExercisesViewModel(src,
        searchDelay: const Duration(milliseconds: 10));
    await _settle();
    final before = src.filters.length;
    vm.setSearch('br');
    vm.setSearch('bra ');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(src.filters.length, before + 1);
    expect(src.filters.last.search, 'bra');
    expect([for (final r in vm.rows) r.exercise.id], ['e1']);
    vm.setSearch('bra');
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(src.filters.length, before + 1); // same term: no new query
    vm.dispose();
  });

  test('bulk actions touch only rows the user may edit', () async {
    final src = source();
    final vm = TeacherExercisesViewModel(src);
    await _settle();
    vm.setSelected({'e1', 'e2', 'gone'});
    final picked =
        vm.selectedRows(vm.rows, canEdit: (e) => e.id != 'e2');
    expect([for (final r in picked) r.exercise.id], ['e1']);
    await vm.bulkPublish(picked, false);
    expect(src.published.single.$1, ['e1']);
    expect(src.published.single.$2, isFalse);
    expect(vm.selected, isEmpty);
    expect(vm.busy, isFalse);
    vm.setSelected({'e1', 'e3'});
    await vm.bulkDelete(vm.selectedRows(vm.rows));
    expect(src.deleted..sort(), ['e1', 'e3']);
    vm.dispose();
  });

  test('publishing is refused while a package misses answers', () async {
    final src = source()
      ..problems = const [
        PackageProblem(sheetCode: 'sheet', missingAnswers: [3])
      ];
    final vm = TeacherExercisesViewModel(src);
    await _settle();
    vm.setSelected({'e2'});
    final picked = vm.selectedRows(vm.rows);
    expect(await vm.bulkPublish(picked, true), hasLength(1));
    expect(src.published, isEmpty);
    expect(vm.selected, {'e2'});
    expect(vm.busy, isFalse);
    // Back to draft needs no check.
    expect(await vm.bulkPublish(picked, false), isEmpty);
    expect(src.published.single.$2, isFalse);
    vm.dispose();
  });

  test('a failed bulk action keeps the ticks and ends busy', () async {
    final src = source()..failWith = StateError('denied');
    final vm = TeacherExercisesViewModel(src);
    await _settle();
    vm.setSelected({'e1'});
    await expectLater(
        vm.bulkPublish(vm.selectedRows(vm.rows), true), throwsStateError);
    expect(vm.selected, {'e1'});
    expect(vm.busy, isFalse);
    vm.dispose();
  });

  test('rebuild indexes counts again and reads page 1', () async {
    final src = source();
    final vm = TeacherExercisesViewModel(src);
    await _settle();
    final calls = src.notIndexedCalls;
    final queries = src.filters.length;
    await vm.rebuildIndexes();
    await _settle();
    expect(src.rebuilds, 1);
    expect(src.notIndexedCalls, calls + 1);
    expect(src.filters.length, queries + 1);
    vm.dispose();
  });
}
