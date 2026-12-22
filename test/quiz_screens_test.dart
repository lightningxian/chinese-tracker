// Quiz screens (owner 2026-12-22): words before the questions, the word
// list, and missed words that come back by days.
import 'package:chinese_tracker/core/router/app_router.dart';
import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/core/session/preview_session.dart';
import 'package:chinese_tracker/core/utils/app_dates.dart';
import 'package:chinese_tracker/features/quiz/quiz_home_screen.dart';
import 'package:chinese_tracker/features/quiz/quiz_play_screen.dart';
import 'package:chinese_tracker/features/quiz/quiz_progress_section.dart';
import 'package:chinese_tracker/features/quiz/quiz_voice.dart';
import 'package:chinese_tracker/features/quiz/quiz_words_screen.dart';
import 'package:chinese_tracker/l10n/l10n.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:chinese_tracker/services/quiz_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _Voice implements QuizVoice {
  _Voice(this.has);
  final bool has;
  final said = <String>[];
  @override
  Future<bool> ready() async => has;
  @override
  Future<void> say(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

class _Auth extends ChangeNotifier implements AuthService {
  @override
  AppUser? get appUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _love = QuizCardWord(hanzi: '爱', pinyin: 'ài', meaning: 'to love / Cinta');
const _eight = QuizCardWord(hanzi: '八', pinyin: 'bā', meaning: 'eight / Delapan');

class _Source implements QuizSource {
  QuizPath path = const QuizPath(hsk: 1, open: true, total: 34, words: 150, unlocked: 3);
  bool passedBefore = false;
  Object? wordsError;
  QuizResult result = const QuizResult(
      correct: 1, total: 1, score: 100, passed: true, pass: 1, unlocked: 1, lastLevel: 34);

  @override
  Future<QuizOverview> overview() async => QuizOverview(ownHsk: 1, paths: [
        path,
        const QuizPath(hsk: 2, open: false, total: 45, words: 199, unlocked: 1, missed: 4, missedDue: 4),
      ]);

  @override
  Future<QuizLevel> start(int hsk, int levelNo, {bool listen = false}) async => QuizLevel(
        hsk: hsk,
        levelNo: levelNo,
        exam: false,
        mistakes: levelNo == 0,
        total: 34,
        pass: 1,
        newWords: levelNo == 0 ? const [] : const [_love, _eight],
        passedBefore: passedBefore,
        questions: const [
          QuizQuestion(id: 'q1', type: 'meaning', prompt: '爱', options: ['to love', 'b', 'c', 'd']),
        ],
      );

  @override
  Future<QuizResult> finish(int hsk, int levelNo, Map<String, int> answers) async => result;

  @override
  Future<List<QuizLevelWords>> words(int hsk) async {
    if (wordsError != null) throw wordsError!;
    return const [
      QuizLevelWords(levelNo: 1, words: [_love]),
      QuizLevelWords(levelNo: 2, words: [_eight]),
    ];
  }
}

void main() {
  final christmas = DateTime(2026, 12, 25);

  Future<void> pump(WidgetTester tester, Widget page, {Size size = const Size(375, 700)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => page),
        GoRoute(
          path: '/student/quiz/:hsk/words',
          builder: (_, s) => QuizWordsScreen(
              hsk: int.parse(s.pathParameters['hsk']!), source: _Source(), voice: _Voice(false)),
        ),
        GoRoute(
          path: '/student/quiz/:hsk/:level',
          builder: (_, s) => Text('opened ${s.pathParameters['hsk']} ${s.pathParameters['level']}'),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a level shows its words one by one, then the questions', (tester) async {
    final voice = _Voice(true);
    await pump(tester, QuizPlayScreen(hsk: 1, levelNo: 1, source: _Source(), voice: voice));
    expect(find.text('爱'), findsOneWidget);
    expect(find.text('ài'), findsOneWidget);
    expect(find.text('to love / Cinta'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Start the questions'), findsNothing);
    expect(find.text('Skip the words'), findsNothing);
    await tester.tap(find.byTooltip('Hear the word'));
    expect(voice.said, ['爱']);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('八'), findsOneWidget);
    expect(find.text('2 of 2'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start the questions'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 1'), findsOneWidget);
  });

  testWidgets('a level passed before can skip its words; no voice, no speaker', (tester) async {
    await pump(tester,
        QuizPlayScreen(hsk: 1, levelNo: 1, source: _Source()..passedBefore = true, voice: _Voice(false)));
    expect(find.byTooltip('Hear the word'), findsNothing);
    await tester.tap(find.text('Skip the words'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 1'), findsOneWidget);
  });

  testWidgets('the word card fits a small phone', (tester) async {
    await pump(tester, QuizPlayScreen(hsk: 1, levelNo: 1, source: _Source()..passedBefore = true, voice: _Voice(true)),
        size: const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.text('Next').hitTestable(), findsOneWidget);
  });

  testWidgets('missed words: how many are due; practise opens the round', (tester) async {
    final s = _Source()
      ..path = const QuizPath(
          hsk: 1, open: true, total: 34, words: 150, unlocked: 3, missed: 7, missedDue: 2);
    await pump(tester, QuizHomeScreen(source: s));
    expect(find.text('Practise my mistakes (2 words today)'), findsOneWidget,
        reason: 'the due ones, and only on an open path');
    expect(find.text('Words'), findsOneWidget);
    await tester.tap(find.text('Practise my mistakes (2 words today)'));
    await tester.pumpAndSettle();
    expect(find.text('opened 1 mistakes'), findsOneWidget);
    // Back on the Quiz home: the numbers are read again.
    s.path = const QuizPath(hsk: 1, open: true, total: 34, words: 150, unlocked: 3);
    GoRouter.of(tester.element(find.text('opened 1 mistakes'))).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('Practise my mistakes'), findsNothing);
  });

  testWidgets('nothing due: when they come back, practising is still possible', (tester) async {
    final s = _Source()
      ..path = QuizPath(
          hsk: 1, open: true, total: 34, words: 150, unlocked: 3, missed: 7, missedNext: christmas);
    final line = 'Missed words: the next ones come back on ${AppDates.dayWithWeekday(christmas)}.';
    await pump(tester, QuizHomeScreen(source: s));
    expect(find.text(line), findsOneWidget);
    expect(find.textContaining('Practise my mistakes'), findsNothing);
    await tester.tap(find.text('Practise now'));
    await tester.pumpAndSettle();
    expect(find.text('opened 1 mistakes'), findsOneWidget);

    await pump(tester, QuizPathScreen(key: UniqueKey(), hsk: 1, source: s));
    expect(find.text(line), findsOneWidget);
    expect(find.byTooltip('HSK 1 words'), findsOneWidget);
  });

  testWidgets('no missed words: nothing about them', (tester) async {
    await pump(tester, QuizHomeScreen(source: _Source()));
    expect(find.text('Practise now'), findsNothing);
    expect(find.textContaining('Practise my mistakes'), findsNothing);
  });

  testWidgets('a practice round says what is left today, else the day', (tester) async {
    Future<void> play(QuizResult r) async {
      await pump(tester,
          QuizPlayScreen(key: UniqueKey(), hsk: 1, levelNo: 0, source: _Source()..result = r, voice: _Voice(false)));
      await tester.tap(find.text('to love'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    QuizResult result(int due, DateTime? next) => QuizResult(
        correct: 1, total: 1, score: 100, passed: true, pass: 1, unlocked: 1, lastLevel: 34,
        missed: 3, missedDue: due, missedNext: next);
    await play(result(2, null));
    expect(find.text('2 words left to practise today.'), findsOneWidget);
    await play(result(0, christmas));
    expect(find.text('Done for today. The next words come back on ${AppDates.dayWithWeekday(christmas)}.'),
        findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the word list, opened from the Quiz home, by level and with sound', (tester) async {
    await pump(tester, QuizHomeScreen(source: _Source()));
    await tester.tap(find.text('Words'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizWordsScreen), findsOneWidget);
    expect(GoRouterState.of(tester.element(find.byType(QuizWordsScreen))).uri.path, '/student/quiz/1/words');
    for (final text in ['HSK 1 words', 'Level 1', '爱', 'Level 2', '八', 'eight / Delapan']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    final voice = _Voice(true);
    await pump(tester, QuizWordsScreen(key: UniqueKey(), hsk: 1, source: _Source(), voice: voice));
    await tester.tap(find.byTooltip('Hear the word').last);
    expect(voice.said, ['八']);
  });

  testWidgets('the level map opens the word list too, and Back returns to it', (tester) async {
    await pump(tester, QuizPathScreen(hsk: 1, source: _Source()));
    await tester.tap(find.byTooltip('HSK 1 words'));
    await tester.pumpAndSettle();
    final words = tester.element(find.byType(QuizWordsScreen));
    expect(GoRouterState.of(words).uri.path, '/student/quiz/1/words');
    GoRouter.of(words).pop();
    await tester.pumpAndSettle();
    expect(find.byType(QuizPathScreen), findsOneWidget);
  });

  testWidgets('the real router: `words` is the word list, not a level', (tester) async {
    late GoRouter router;
    await tester.pumpWidget(ChangeNotifierProvider<AuthService>(
      create: (_) => _Auth(),
      child: Builder(builder: (context) {
        router = AppRouter.create(context.read<AuthService>());
        return const SizedBox();
      }),
    ));
    String routeOf(String path) => router.configuration.findMatch(Uri.parse(path)).last.route.path;
    expect(routeOf('/student/quiz/1/words'), 'words');
    expect(routeOf('/student/quiz/1/3'), ':level');
    expect(routeOf('/student/quiz/1/mistakes'), ':level');
    router.dispose();
  });

  testWidgets('the progress report counts missed words, resting ones too: not a task', (tester) async {
    final path = QuizPathSummary.listFrom({
      'hsk1': {'total': 34, 'best': {'1': 80}},
      'missed': {'hsk1': ['爱', '八']},
    }).single;
    await pump(tester, Scaffold(body: QuizPathRow(path: path)));
    expect(find.text('Missed words: 2'), findsOneWidget);
    expect(find.textContaining('to practise'), findsNothing);
  });

  testWidgets('a word list that fails says so and loads again', (tester) async {
    final s = _Source()..wordsError = Exception('offline');
    await pump(tester, QuizWordsScreen(hsk: 1, source: s, voice: _Voice(false)));
    expect(find.text('The words could not be opened.'), findsOneWidget);
    s.wordsError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('爱'), findsOneWidget);
  });

  // Owner 2026-12-22: an admin tries the Quiz in a preview.
  group('a passed level in a preview', () {
    const note = 'Preview: this result is not saved.';
    tearDown(() => ActiveFirebase.use(null));

    Future<void> play(WidgetTester tester, {required bool preview, String viewUid = ''}) async {
      if (preview) ActiveFirebase.use(_FakeApp());
      await pump(
        tester,
        ChangeNotifierProvider<PreviewSession>(
          create: (_) => _Preview(viewUid),
          child: QuizPlayScreen(
              hsk: 1, levelNo: 1, source: _Source()..passedBefore = true, voice: _Voice(false)),
        ),
      );
      await tester.tap(find.text('Skip the words'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('to love'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Level passed!'), findsOneWidget);
    }

    testWidgets('of a real student is not saved and opens nothing', (tester) async {
      await play(tester, preview: true, viewUid: 's1');
      expect(find.text(note), findsOneWidget);
      expect(find.text('Next level'), findsNothing);
    });

    testWidgets('of the sample student is saved', (tester) async {
      await play(tester, preview: true);
      expect(find.text(note), findsNothing);
      expect(find.text('Next level'), findsOneWidget);
    });

    testWidgets('is as before in the real app', (tester) async {
      await play(tester, preview: false);
      expect(find.text(note), findsNothing);
      expect(find.text('Next level'), findsOneWidget);
    });
  });
}

class _FakeApp extends Fake implements FirebaseApp {}

class _Preview extends PreviewSession {
  _Preview(this.viewUid);
  final String viewUid;
  @override
  PreviewInfo get current => PreviewInfo(
      kind: PreviewKind.student, name: 'x', viewUid: viewUid, expiresAt: DateTime(2027));
  @override
  bool get busy => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
