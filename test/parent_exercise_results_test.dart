import 'package:chinese_tracker/features/parent/parent_exercise_results.dart';
import 'package:chinese_tracker/features/progress/student_progress_report_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/models/exercise_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// Owner 2026-12-22: a parent opens the child's answers from the first tab.
void main() {
  ExerciseResult result(int n) => ExerciseResult(
        id: 'r$n',
        studentId: 's1',
        exerciseId: 'e$n',
        score: 80,
        exerciseTitle: 'Exercise $n',
        correct: 4,
        total: 5,
        submittedAt: DateTime(2026, 12, n),
      );

  testWidgets('newest five first, Show all, a tap opens the review', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, state) => Scaffold(
          body: SingleChildScrollView(
            child: ParentExerciseResults(
              childId: 's1',
              results: Stream.value([for (var n = 1; n <= 7; n++) result(n)]),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/parent/exercise-result/:id',
        builder: (_, state) => Text('review ${state.pathParameters['id']}'),
      ),
    ]);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Exercise 7'), findsOneWidget);
    expect(find.text('Exercise 3'), findsOneWidget);
    expect(find.text('Exercise 2'), findsNothing);
    await tester.tap(find.text('Show all 7'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise 1'), findsOneWidget);
    await tester.tap(find.text('Exercise 7'));
    await tester.pumpAndSettle();
    expect(find.text('review r7'), findsOneWidget);
  });

  test('typing is not called Reading', () {
    final l = AppLocalizationsEn();
    expect(practiceSkillLabel(l, 'reading'), 'Reading');
    expect(practiceSkillLabel(l, 'typing'), 'Typing (Writing)');
    expect(practiceSkillLabel(l, 'mixed'), 'Mixed');
  });
}
