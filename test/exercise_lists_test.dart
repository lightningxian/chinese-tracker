import 'package:chinese_tracker/core/utils/exercise_utils.dart';
import 'package:chinese_tracker/core/utils/teacher_activity_utils.dart';
import 'package:chinese_tracker/core/utils/teacher_stats_utils.dart';
import 'package:chinese_tracker/core/widgets/exercise_results_list.dart';
import 'package:chinese_tracker/core/widgets/exercise_widgets.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_assignment.dart';
import 'package:chinese_tracker/models/exercise_mistakes.dart';
import 'package:chinese_tracker/models/exercise_result.dart';
import 'package:chinese_tracker/models/student_assigned_exercise.dart';
import 'package:chinese_tracker/services/admin_ops_report_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-22: due dates and Overdue on the student's cards, no 0% for
// an attempt that waits for marking, the mistakes card.
void main() {
  final now = DateTime.now();
  DateTime day(int plus) => DateTime(now.year, now.month, now.day + plus);

  StudentAssignedExercise item(String id, {String? title, int? due}) =>
      StudentAssignedExercise(
        exercise: Exercise(
          id: id,
          title: title ?? id,
          instructions: '',
          order: 0,
          teacherId: 't1',
          questions: const [],
          isPublished: true,
          bankSheets: const ['H1'],
        ),
        assignment: ExerciseAssignment(
          id: '${id}_s1',
          exerciseId: id,
          studentId: 's1',
          teacherId: 't1',
          dueDate: due == null ? null : day(due),
        ),
      );

  ExerciseResult result(String exerciseId, int score,
          {bool pending = false, String id = 'r', int daysAgo = 0}) =>
      ExerciseResult(
        id: id,
        studentId: 's1',
        exerciseId: exerciseId,
        score: score,
        exerciseTitle: exerciseId,
        correct: 0,
        total: 1,
        submittedAt: now.subtract(Duration(days: daysAgo)),
        status: pending ? 'pending_marking' : 'final',
      );

  group('order and counts', () {
    test('overdue, nearest due, no date, done; title breaks a tie', () {
      final items = [
        item('done', due: -5),
        item('nodate'),
        item('next month', due: 30),
        item('b tomorrow', due: 1),
        item('a tomorrow', due: 1),
        item('late', due: -1),
        item('very late', due: -9),
      ];
      final done = ExerciseUtils.doneIds([result('done', 80)]);
      items.sort((a, b) => ExerciseUtils.compareAssigned(a, b, done: done));
      expect(items.map((i) => i.exercise.id), [
        'very late', 'late', 'a tomorrow', 'b tomorrow', 'next month', //
        'nodate', 'done',
      ]);
      expect(ExerciseUtils.homeworkCounts(items, done: done),
          (pending: 4, overdue: 2, done: 1));
    });

    test('due today is not overdue, and a waiting attempt is done', () {
      final items = [item('today', due: 0), item('essay', due: -2)];
      final results = [result('essay', 0, pending: true)];
      expect(
        ExerciseUtils.homeworkCounts(items,
            done: ExerciseUtils.doneIds(results)),
        (pending: 1, overdue: 0, done: 1),
      );
    });
  });

  group('a waiting attempt has no score', () {
    final results = [
      result('a', 60, id: 'r1'),
      result('a', 90, id: 'r2', pending: true),
      result('essay', 0, id: 'r3', pending: true),
    ];

    test('best scores, average and best leave it out; attempts count it', () {
      expect(ExerciseUtils.bestScores(results), {'a': 60});
      expect(ExerciseUtils.doneIds(results), {'a', 'essay'});
      expect(ExerciseUtils.resultStats(results),
          (attempts: 3, average: 60, best: 60));
      expect(ExerciseUtils.resultStats([results.last]),
          (attempts: 1, average: null, best: null));
    });

    test('the server average without the waiting ones', () {
      expect(
        ExerciseUtils.averageWithoutWaiting(
            attempts: 3, average: 50, waiting: results.skip(1)),
        60,
      );
      expect(
        ExerciseUtils.averageWithoutWaiting(
            attempts: 1, average: 0, waiting: [results.last]),
        isNull,
      );
      expect(
        ExerciseUtils.averageWithoutWaiting(
            attempts: 0, average: null, waiting: const []),
        isNull,
      );
    });

    test('an old result has no status and stays final', () {
      final old = ExerciseResult.fromMap('x', {'exerciseId': 'a', 'score': 70});
      expect(ExerciseUtils.bestScores([old]), {'a': 70});
    });

    test('staff: handed in, not overdue, not in the averages', () {
      const student = AppUser(
          uid: 's1', email: 's@x', name: 'Mei', role: 'student', level: 'HSK 1');
      final late = item('essay', due: -3);
      final overview = TeacherActivityUtils.buildHomeworkOverview(
        students: const [student],
        assignments: [late.assignment],
        results: results,
        exercisesById: {'essay': late.exercise},
      );
      expect(overview.completed, 1);
      expect(overview.overdue, 0);
      expect(overview.rows.single.isDone, isTrue);
      expect(overview.rows.single.bestScore, isNull);

      final roster = TeacherStatsUtils.buildStudentRosters(
        students: const [student],
        progress: const [],
        assignments: [late.assignment],
        results: results,
        classTerms: const [],
        attendance: const [],
        lessonsByOwnerId: const {},
      ).single;
      expect(roster.homeworkCompleted, 1);
      expect(roster.homeworkOverdue, 0);

      final row = AdminOpsReportService.progressByLevel(
        students: const [student],
        assignments: [late.assignment, item('a').assignment],
        results: results,
      ).single.students.single;
      expect(row.completed, 2);
      expect(row.averageScore, 60);
    });
  });

  Future<void> pump(WidgetTester tester, Widget child,
      {String locale = 'en', double width = 360}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ));
  }

  group('cards', () {
    testWidgets('the grid shows due, Overdue and waiting', (tester) async {
      final opened = <String>[];
      await pump(
        tester,
        AssignedExerciseGrid(
          width: 328,
          items: [
            item('Late', due: -1),
            item('Soon', due: 2),
            item('Essay', due: -4),
            item('Good', due: -4),
          ],
          results: [result('Essay', 0, pending: true), result('Good', 80)],
          onOpen: (e) => opened.add(e.id),
        ),
      );
      final late = ExerciseUtils.formatDueDate(day(-1));
      final soon = ExerciseUtils.formatDueDate(day(2));
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Overdue · $late'), findsOneWidget);
      expect(find.text('To do'), findsOneWidget);
      expect(find.text('Due $soon'), findsOneWidget);
      expect(find.text('Waiting for marking'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.textContaining('80%'), findsOneWidget);
      expect(find.textContaining('0%'), findsOneWidget, reason: 'only the 80%');
      await tester.tap(find.text('Soon'));
      expect(opened, ['Soon']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a history row opens; waiting shows no percent',
        (tester) async {
      var opened = 0;
      await pump(
        tester,
        Column(children: [
          ExerciseResultTile(
              result: result('Essay', 0, pending: true),
              onTap: () => opened++),
          ExerciseResultTile(result: result('Final', 0)),
        ]),
      );
      expect(find.text('Waiting for marking'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      await tester.tap(find.text('Essay'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });

    ExerciseMistakes mistakes(List<String> dueDays) => ExerciseMistakes([
          for (final (i, d) in dueDays.indexed)
            MistakeItem(questionId: 'q$i', exerciseId: 'e', dueDay: d),
        ]);

    testWidgets('my mistakes: some today, none today, none at all',
        (tester) async {
      var opened = 0;
      Widget card(List<String> days) => MistakesCard(
            mistakes: mistakes(days),
            today: '20261222',
            onPractise: () => opened++,
          );
      await pump(tester, card(['20261222', '20261220', '20261225']));
      expect(find.text('My mistakes (3)'), findsOneWidget);
      expect(find.text('2 to practise today'), findsOneWidget);
      await tester.tap(find.text('Practise'));
      expect(opened, 1);

      await pump(tester, card(['20261225', '20261224']));
      expect(find.textContaining('come back on Thu, 24 Dec 2026'),
          findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(find.text('My mistakes (2)'));
      expect(opened, 1);

      await pump(tester, card(const []));
      expect(find.byType(Text), findsNothing);

      await pump(tester, card(['20261222']), locale: 'id', width: 320);
      expect(find.text('Soal yang salah (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
