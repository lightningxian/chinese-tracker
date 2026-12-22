// Owner 2026-12-22: the results page of one exercise, without Firebase.
import 'package:chinese_tracker/features/teacher/exercise_results_page.dart';
import 'package:chinese_tracker/features/teacher/exercise_results_view_model.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_assignment.dart';
import 'package:chinese_tracker/models/exercise_result.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

ExerciseAssignment _as(String student, {DateTime? due}) => ExerciseAssignment(
      id: 'e1_$student',
      exerciseId: 'e1',
      studentId: student,
      teacherId: 't1',
      dueDate: due,
    );

/// Points: 1 = right, 0 = wrong, '?' waits for a teacher, 7 = 7 of 10 marks.
ExerciseResult _result(String student, int n, int score,
        {Map<String, Object> points = const {},
        bool pending = false,
        bool late = false}) =>
    ExerciseResult(
      id: 'r_${student}_$n',
      studentId: student,
      exerciseId: 'e1',
      score: score,
      submittedAt: DateTime(2026, 12, n),
      status: pending ? 'pending_marking' : 'final',
      late: late,
      points: {
        for (final e in points.entries)
          e.key: e.value == '?'
              ? const QuestionPoints(
                  earned: 0, max: 10, review: true, reason: 'free_writing')
              : QuestionPoints(
                  earned: (e.value as int).toDouble(),
                  max: e.key == 'essay' ? 10 : 1),
      },
    );

PackageQuestion _q(String id, int? number,
        {ExerciseType type = ExerciseType.multipleChoice, String? prompt}) =>
    PackageQuestion(
      number: number,
      item: QuestionBankItem(
        id: id,
        ownerId: 'o',
        type: type,
        question: ExerciseQuestion(
            prompt: prompt ?? 'prompt $id', options: const ['A', 'B']),
        sheetCode: number == null ? null : 'SC1-04',
      ),
    );

class _Source implements ExerciseResultsSource {
  _Source({
    this.assigned = const [],
    this.done = const [],
    this.items = const [],
    this.published = true,
  });

  final List<ExerciseAssignment> assigned;
  final List<ExerciseResult> done;
  final List<PackageQuestion> items;
  final bool published;
  final reminded = <List<String>>[];
  Object? failWith;

  @override
  Future<Exercise?> exercise(String id) async {
    if (failWith != null) throw failWith!;
    return Exercise(
      id: id,
      title: 'Lesson 4',
      instructions: '',
      teacherId: 't1',
      questions: const [],
      order: 0,
      isPublished: published,
    );
  }

  @override
  Future<List<ExerciseAssignment>> assignments(String exerciseId) async =>
      assigned;

  @override
  Future<List<ExerciseResult>> results(String exerciseId) async => done;

  @override
  Future<Map<String, AppUser>> users(Set<String> ids) async => {
        for (final id in ids)
          if (id != 'gone')
            id: AppUser(uid: id, email: '', name: 'Name $id', role: 'student'),
      };

  @override
  Future<List<PackageQuestion>> questions(Exercise exercise) async => items;

  @override
  Future<HomeworkReminder> remind(String exerciseId, List<String> ids) async {
    reminded.add(ids);
    return HomeworkReminder(sent: ids.length - 1, skipped: 1);
  }
}

void main() {
  final yesterday = DateTime.now().subtract(const Duration(days: 1));
  final nextWeek = DateTime.now().add(const Duration(days: 7));

  Future<ExerciseResultsViewModel> open(_Source src) async {
    final vm = ExerciseResultsViewModel(src, 'e1');
    addTearDown(vm.dispose);
    while (vm.loading) {
      await Future<void>.delayed(Duration.zero);
    }
    return vm;
  }

  _Source classOfSix() => _Source(
        assigned: [
          _as('done', due: yesterday),
          _as('late', due: yesterday),
          _as('todo', due: nextWeek),
          _as('nodate'),
          _as('wait', due: yesterday),
          _as('gone'),
        ],
        done: [
          // Out of order on purpose: the first try is the oldest.
          _result('done', 5, 90),
          _result('done', 2, 40),
          _result('wait', 3, 0, pending: true),
          _result('wait', 1, 60),
          _result('left', 4, 0),
        ],
      );

  test('students by status: late, not finished, waiting, done', () async {
    final vm = await open(classOfSix());
    StudentResultRow row(String id) =>
        vm.students.firstWhere((s) => s.studentId == id);
    expect(vm.students.first.studentId, 'late');
    expect(row('late').status, StudentResultStatus.late);
    expect(row('todo').status, StudentResultStatus.notFinished);
    expect(row('nodate').status, StudentResultStatus.notFinished);
    // Finished after the due date is done, not late.
    expect(row('done').status, StudentResultStatus.done);
    expect(row('done').first!.score, 40);
    expect(row('done').best, 90);
    // The attempt that waits has no score; the best is the final one.
    expect(row('wait').status, StudentResultStatus.waiting);
    expect(row('wait').best, 60);
    // Unassigned after doing it: still here, and never reminded.
    expect(row('left').assigned, isFalse);
    expect(vm.toRemind..sort(), ['gone', 'late', 'nodate', 'todo']);
    vm.setGroup(StudentResultStatus.late);
    expect([for (final s in vm.shownStudents) s.studentId], ['late']);
  });

  test('a draft reminds nobody', () async {
    final vm = await open(_Source(assigned: [_as('a')], published: false));
    expect(vm.toRemind, isEmpty);
  });

  test('reminders go out in calls of at most 100', () async {
    final src = _Source(assigned: [for (var i = 0; i < 130; i++) _as('s$i')]);
    final vm = await open(src);
    final r = await vm.remind();
    expect([for (final c in src.reminded) c.length], [100, 30]);
    expect((r.sent, r.skipped), (128, 2));
    expect(vm.reminded, isTrue);
  });

  test('questions: first tries only, hardest first', () async {
    final vm = await open(_Source(
      assigned: [_as('a'), _as('b'), _as('c'), _as('d')],
      items: [
        _q('easy', 1),
        _q('hard', 2),
        _q('unseen', 3),
        _q('essay', 4, type: ExerciseType.essay),
      ],
      done: [
        _result('a', 1, 50, points: {'easy': 1, 'hard': 0, 'essay': 7}),
        // A second, perfect try does not count.
        _result('a', 2, 100, points: {'easy': 1, 'hard': 1, 'essay': 10}),
        _result('b', 1, 100, points: {'easy': 1, 'hard': 1, 'essay': '?'}),
        _result('c', 1, 50, points: {'easy': 1, 'hard': 0}),
        // An exam sent after its time: 0 for everything, left out.
        _result('d', 1, 0, late: true, points: {'easy': 0, 'hard': 0}),
      ],
    ));
    expect([for (final q in vm.questions) q.question.item.id],
        ['hard', 'essay', 'easy']);
    final hard = vm.questions.first;
    expect((hard.right, hard.students, hard.percent), (1, 3, 33));
    // Free writing: the average mark, once it is marked.
    final essay = vm.questions[1];
    expect((essay.students, essay.waiting, essay.percent), (1, 1, 70));
    expect(vm.questions.last.percent, 100);
  });

  test('a failed read shows its error and can be tried again', () async {
    final src = classOfSix()..failWith = StateError('offline');
    final vm = await open(src);
    expect(vm.error, isStateError);
    src.failWith = null;
    await vm.load();
    expect(vm.error, isNull);
    expect(vm.students, hasLength(7));
  });

  Future<void> pump(WidgetTester tester, _Source src, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/teacher/exercise/e1/results',
      routes: [
        GoRoute(
          path: '/teacher/exercise/:id/results',
          builder: (_, s) => ExerciseResultsPage(
              exerciseId: s.pathParameters['id']!, embedded: true, source: src),
        ),
        GoRoute(
          path: '/teacher/exercise-result/:id',
          builder: (_, s) => Text('attempt ${s.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(1200, 900), Size(360, 740)]) {
    testWidgets('page at ${size.width.round()} px', (tester) async {
      final src = _Source(
        assigned: [_as('a', due: yesterday), _as('b', due: yesterday)],
        done: [_result('b', 1, 0, points: {'q1': 0})],
        items: [_q('q1', 14, prompt: '一个很长的故事。\n\n他是谁?')],
      );
      await pump(tester, src, size);
      expect(tester.takeException(), isNull);
      expect(find.text('Late (1)'), findsOneWidget);
      expect(find.text('0%'), findsWidgets);

      await tester.tap(find.text('Remind 1 student'));
      await tester.pumpAndSettle();
      expect(src.reminded.single, ['a']);

      await tester.tap(find.text('Questions'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Question 14 · SC1-04'), findsOneWidget);
      expect(find.text('他是谁?'), findsOneWidget);
      expect(find.text('0 of 1 students right'), findsOneWidget);

      await tester.tap(find.text('Students'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Name b'));
      await tester.tap(find.text('Name b'));
      await tester.pumpAndSettle();
      expect(find.text('attempt r_b_1'), findsOneWidget);
    });
  }

  testWidgets('several attempts are listed first', (tester) async {
    await pump(
      tester,
      _Source(
        assigned: [_as('a')],
        done: [_result('a', 1, 40), _result('a', 2, 80)],
      ),
      const Size(1200, 900),
    );
    await tester.tap(find.text('Name a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Attempt 1'));
    await tester.pumpAndSettle();
    expect(find.text('attempt r_a_1'), findsOneWidget);
  });
}
