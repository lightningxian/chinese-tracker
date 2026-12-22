// The exercise player as the student sees it (owner 2026-12-22): sending asks
// once, Done on the last question only closes the keyboard, the start screen
// of a timed practice, and My mistakes.
import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/features/student/exercise_play_view_model.dart';
import 'package:chinese_tracker/features/student/exercise_result_view.dart';
import 'package:chinese_tracker/features/student/exercise_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth extends ChangeNotifier implements AuthService {
  @override
  AppUser? get appUser =>
      const AppUser(uid: 's1', email: '', name: 'Student', role: 'student');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session implements ExercisePlaySession {
  _Session(this.exercise, this.left);
  final int? left;
  int sent = 0;
  @override
  final Exercise exercise;
  @override
  final answers = <String, PlayAnswer>{};
  @override
  List<PlayQuestion> get questions => const [
        PlayQuestion(
            id: 'q1', type: ExerciseType.multipleChoice, prompt: 'one', options: ['a', 'b']),
        PlayQuestion(id: 'q2', type: ExerciseType.typeHanzi, prompt: 'two'),
      ];
  @override
  String get passage => '';
  @override
  ExerciseCategory get category => ExerciseCategory.exercise;
  @override
  int? get remainingSeconds => null;
  @override
  int? get attemptNo => null;
  @override
  void answer(PlayQuestion question, PlayAnswer? answer) => answers[question.id] = answer!;
  @override
  Future<PlayResult> finish({required int durationSeconds, String? submitId}) async {
    sent++;
    return PlayResult(
      score: 50,
      correct: 1,
      total: 2,
      resultId: left == null ? 'r1' : '',
      left: left,
      review: const {
        'q1': AnswerCheck(correct: true, correctIndex: 0),
        'q2': AnswerCheck(correct: false, accepted: ['你']),
      },
    );
  }
}

class _Source implements ExercisePlaySource {
  _Source({this.limit, this.left, this.none = false});
  final int? limit;
  final int? left;
  final bool none;
  _Session? session;
  @override
  Future<bool> canAccess(String exerciseId) async => true;
  @override
  Future<Exercise?> getExercise(String exerciseId) async => Exercise(
        id: exerciseId,
        title: 'Homework 1',
        instructions: '',
        teacherId: 't1',
        questions: const [],
        order: 0,
        bankQuestionIds: const ['q1', 'q2'],
        timeLimitMinutes: limit,
      );
  @override
  Future<ExercisePeek> peek(Exercise exercise) async => ExercisePeek(
      category: ExerciseCategory.exercise,
      oneAttempt: false,
      questionCount: 2,
      timeLimitMinutes: limit);
  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) async {
    if (none) throw const NoMistakesException();
    return session = _Session(exercise, left);
  }
}

class _FakeApp extends Fake implements FirebaseApp {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> visited;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    visited = [];
    for (final name in const [
      'com.ryanheise.audio_session',
      'com.ryanheise.just_audio.methods',
      'easy_study/screen',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
  });

  Future<void> open(WidgetTester tester, _Source source, {bool mistakes = false}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/play',
      routes: [
        GoRoute(
          path: '/play',
          builder: (_, __) => mistakes
              ? ExerciseScreen.mistakes(source: source)
              : ExerciseScreen(exerciseId: 'ex1', source: source),
        ),
        GoRoute(
          path: '/student/mistakes',
          builder: (_, state) {
            visited.add('${state.uri}');
            return const Text('MISTAKES');
          },
        ),
        GoRoute(path: '/student', builder: (_, state) => Text('HOME ${state.uri}')),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AuthService>.value(
      value: _FakeAuth(),
      child: MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('Done on the last question closes the keyboard; Submit asks once',
      (tester) async {
    final source = _Source();
    await open(tester, source);
    await tester.tap(find.text('a'));
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '你');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(source.session!.sent, 0);

    await tester.tap(find.text('Submit answers'));
    await tester.pumpAndSettle();
    expect(find.text('All 2 answered. Send now?'), findsOneWidget);
    expect(source.session!.sent, 0);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(source.session!.sent, 1);

    final view = tester.widget<ExerciseResultView>(find.byType(ExerciseResultView));
    view.onPractiseWrong!();
    await tester.pumpAndSettle();
    expect(visited, ['/student/mistakes?result=r1']);
    await close(tester);
  });

  testWidgets('leaving practice says how long the answers are kept', (tester) async {
    await open(tester, _Source());
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('kept on this device for 14 days'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a timed practice waits at its start screen', (tester) async {
    final source = _Source(limit: 20);
    await open(tester, source);
    expect(find.textContaining('The clock starts when you press Start'), findsOneWidget);
    expect(find.textContaining('Time limit: 20 minutes'), findsOneWidget);
    expect(source.session, isNull);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(source.session, isNotNull);
    expect(find.text('20:00'), findsOneWidget);
    await close(tester);
  });

  testWidgets('My mistakes: same player, how many are left, no practise button',
      (tester) async {
    final source = _Source(left: 3);
    await open(tester, source, mistakes: true);
    expect(find.text('My mistakes'), findsOneWidget);
    await tester.tap(find.text('a'));
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit answers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    final view = tester.widget<ExerciseResultView>(find.byType(ExerciseResultView));
    expect(view.data.result.left, 3);
    expect(view.onPractiseWrong, isNull);
    expect(view.onTryAgain, isNotNull);
    view.onDone();
    await tester.pumpAndSettle();
    expect(find.text('HOME /student?tab=exercises'), findsOneWidget);
    await close(tester);
  });

  testWidgets('My mistakes: nothing to practise', (tester) async {
    await open(tester, _Source(none: true), mistakes: true);
    expect(find.text('Nothing to practise now'), findsOneWidget);
    await close(tester);
  });

  /// Answers one question and sends; what is on the device just before.
  Future<Set<String>> answerAndSend(WidgetTester tester) async {
    await open(tester, _Source());
    await tester.tap(find.text('a'));
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();
    final kept = (await SharedPreferences.getInstance()).getKeys();
    await tester.tap(find.text('Submit answers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseResultView), findsOneWidget);
    return kept;
  }

  // Owner 2026-12-22: an admin tries an exercise in a preview.
  testWidgets('a preview says the result is not saved and keeps no answers',
      (tester) async {
    ActiveFirebase.use(_FakeApp());
    addTearDown(() => ActiveFirebase.use(null));
    expect(await answerAndSend(tester), isEmpty);
    expect(find.text('Preview: this result is not saved.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('leaving a preview does not promise that answers are kept',
      (tester) async {
    ActiveFirebase.use(_FakeApp());
    addTearDown(() => ActiveFirebase.use(null));
    await open(tester, _Source());
    await tester.tap(find.text('a'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('kept on this device'), findsNothing);
    expect(find.textContaining('not saved if you leave now'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a preview sends no writing to a teacher', (tester) async {
    ActiveFirebase.use(_FakeApp());
    addTearDown(() => ActiveFirebase.use(null));
    await answerAndSend(tester);
    expect(
        tester.widget<ExerciseResultView>(find.byType(ExerciseResultView)).saved,
        isFalse);
    await close(tester);
  });

  testWidgets('a student\'s own result has no such note', (tester) async {
    expect(await answerAndSend(tester), {'exercise_draft_v1_s1_ex1'});
    expect(find.text('Preview: this result is not saved.'), findsNothing);
    await close(tester);
  });
}
