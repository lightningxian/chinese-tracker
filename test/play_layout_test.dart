import 'package:chinese_tracker/features/student/widgets/play_layout.dart';
import 'package:chinese_tracker/features/student/widgets/question_answer_view.dart';
import 'package:chinese_tracker/features/student/widgets/story_pages.dart';
import 'package:chinese_tracker/features/student/widgets/story_view.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-04: exercises and tests as a sheet of paper, a question map,
// "Check again" and keys.
void main() {
  const choice = PlayQuestion(
    id: 'k-1',
    type: ExerciseType.multipleChoice,
    prompt: '你好',
    options: ['a', 'b', 'c', 'd'],
  );
  const typed = PlayQuestion(id: 'k-2', type: ExerciseType.typeHanzi, prompt: '__');

  test('a key picks the choice in that place on screen', () {
    final order = QuestionAnswerViewOrders.order('k-1', choice.options);
    for (var p = 0; p < 4; p++) {
      expect(QuestionAnswerViewOrders.indexAt(choice, p), order[p]);
    }
    expect(QuestionAnswerViewOrders.indexAt(choice, 4), isNull);
    expect(QuestionAnswerViewOrders.indexAt(typed, 0), isNull);
  });

  Widget app(Widget child, Size size) => MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      );

  Widget layout({required bool rail, List<Widget> side = const []}) => PlayLayout(
        map: QuestionMap(
          count: 5,
          current: 1,
          rail: rail,
          isAnswered: (i) => i == 0,
          isFlagged: (i) => i == 2,
          onTap: (_) {},
        ),
        side: side,
        main: const [Text('QUESTION')],
        bottomBar: const Text('BAR'),
      );

  Finder page(String part, [Object? pageKey]) => find.byKey(ValueKey((part, pageKey)));

  Future<void> sized(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('wide: map in a rail, question in a paper column', (tester) async {
    await sized(tester, const Size(1600, 900));
    await tester.pumpWidget(app(layout(rail: true), const Size(1600, 900)));
    expect(find.text('Questions'), findsOneWidget);
    expect(find.text('1 of 5 answered'), findsOneWidget);
    expect(tester.getSize(page('play-main')).width,
        lessThanOrEqualTo(PlayLayout.paperWidth));
    expect(find.text('BAR'), findsOneWidget);
  });

  testWidgets('wide with a reading text: two pages', (tester) async {
    await sized(tester, const Size(1600, 900));
    await tester.pumpWidget(app(
        layout(rail: true, side: const [Text('PASSAGE')]), const Size(1600, 900)));
    expect(page('play-side'), findsOneWidget);
    expect(page('play-main'), findsOneWidget);
    expect(tester.getCenter(find.text('PASSAGE')).dx,
        lessThan(tester.getCenter(find.text('QUESTION')).dx));
  });

  testWidgets('phone: one column, map as a strip', (tester) async {
    await sized(tester, const Size(400, 800));
    await tester.pumpWidget(app(
        layout(rail: false, side: const [Text('PASSAGE')]), const Size(400, 800)));
    expect(find.text('Questions'), findsNothing);
    expect(find.text('5'), findsOneWidget);
    expect(page('play-side'), findsNothing);
    expect(page('play-main'), findsOneWidget);
  });

  // Owner 2026-12-18: the strip follows you, shows sections, opens every
  // question at once.
  test('sections: groups in order and a short mark for the strip', () {
    final groups = questionGroups(5, ['一、选择', '一、选择', '二、写拼音', '', '']);
    expect(groups.map((g) => g.$1), ['一、选择', '二、写拼音', '']);
    expect(groups.map((g) => g.$2), [
      [0, 1],
      [2],
      [3, 4],
    ]);
    expect(sectionMark('一、选择正确的意思'), '一、选择');
    expect(sectionMark('一、听力 · 第一部分'), '听力 1');
    expect(sectionMark('三、阅读 · 第三部分 · 第83-86题'), '阅读 3');
    expect(sectionMark('Reading'), 'Reading');
    expect(sectionMark('A very long heading'), 'A');
    expect(sectionMark(''), '');
  });

  testWidgets('phone: the current number is scrolled into view', (tester) async {
    await sized(tester, const Size(400, 800));
    Widget strip(int current) => app(
          QuestionMap(
            count: 30,
            current: current,
            rail: false,
            isAnswered: (i) => i < 3,
            isFlagged: (_) => false,
            onTap: (_) {},
          ),
          const Size(400, 800),
        );
    await tester.pumpWidget(strip(0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('25')).dx, greaterThan(400));
    await tester.pumpWidget(strip(24));
    await tester.pumpAndSettle();
    final x = tester.getCenter(find.text('25')).dx;
    expect(x, inInclusiveRange(0, 400));
  });

  testWidgets('phone: the count opens every question; first open, submit', (tester) async {
    await sized(tester, const Size(400, 800));
    int? went;
    var sent = 0;
    await tester.pumpWidget(app(
      QuestionMap(
        count: 12,
        current: 0,
        rail: false,
        isAnswered: (i) => i != 4,
        isFlagged: (_) => false,
        onTap: (i) => went = i,
        sections: [for (var i = 0; i < 12; i++) i < 6 ? '一、选择正确的意思' : '二、写拼音'],
        onSubmit: () => sent++,
      ),
      const Size(400, 800),
    ));
    await tester.pumpAndSettle();
    expect(find.text('一、选择'), findsOneWidget);
    expect(find.text('二、写拼'), findsOneWidget);
    await tester.tap(find.text('11/12'));
    await tester.pumpAndSettle();
    expect(find.text('All questions'), findsOneWidget);
    expect(find.text('一、选择正确的意思'), findsOneWidget);
    expect(find.text('二、写拼音'), findsOneWidget);
    await tester.tap(find.text('Go to question 5'));
    await tester.pumpAndSettle();
    expect(went, 4);
    expect(find.text('All questions'), findsNothing);

    await tester.tap(find.text('11/12'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit answers'));
    await tester.tap(find.text('Submit answers'));
    await tester.pumpAndSettle();
    expect(sent, 1);
  });

  testWidgets('keys choose and move; not while typing', (tester) async {
    int? chosen;
    var next = 0;
    await tester.pumpWidget(app(
      PlayKeys(
        question: choice,
        onChoice: (i) => chosen = i,
        onNext: () => next++,
        onBack: null,
        child: const Column(children: [TextField()]),
      ),
      const Size(800, 600),
    ));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    expect(chosen, QuestionAnswerViewOrders.order('k-1', choice.options)[1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(next, 1);

    chosen = null;
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(chosen, isNull);
  });

  // Owner 2026-12-22: the next question opened scrolled down, and picking a
  // number inside a story did nothing.
  for (final size in const [Size(400, 700), Size(1600, 700)]) {
    testWidgets('another page opens at its top (${size.width})', (tester) async {
      await sized(tester, size);
      Widget at(int question) => app(
            PlayLayout(
              pageKey: question,
              map: const SizedBox(),
              side: const [SizedBox(height: 2000, child: Text('SIDE'))],
              main: [Text('Q$question'), const SizedBox(height: 2000)],
              bottomBar: const Text('BAR'),
            ),
            size,
          );
      await tester.pumpWidget(at(1));
      final parts = size.width > 1100 ? ['play-side', 'play-main'] : ['play-main'];
      double offset(String part, int q) => tester
          .state<ScrollableState>(
              find.descendant(of: page(part, q), matching: find.byType(Scrollable)).first)
          .position
          .pixels;
      for (final part in parts) {
        await tester.drag(page(part, 1), const Offset(0, -500));
        await tester.pump();
        expect(offset(part, 1), greaterThan(300));
      }
      await tester.pumpWidget(at(2));
      for (final part in parts) {
        expect(offset(part, 2), 0);
      }
      await tester.pumpWidget(at(1));
      expect(offset('play-main', 1), 0, reason: 'going back too');
    });
  }

  testWidgets('a question picked inside a story is scrolled to', (tester) async {
    const size = Size(400, 700);
    await sized(tester, size);
    final story = '很长的故事。' * 60;
    final questions = [
      for (var i = 0; i < 4; i++)
        PlayQuestion(
          id: 's-$i',
          type: ExerciseType.multipleChoice,
          prompt: '$story\n\n问题$i？',
          options: const ['a', 'b', 'c', 'd'],
        ),
    ];
    final storyPage = StoryPages.of(questions).first!;
    Widget at(int current, int jumps) => app(
          PlayLayout(
            pageKey: 0,
            map: const SizedBox(),
            main: [
              StoryCard(story: storyPage.story),
              StoryQuestions(
                page: storyPage,
                questions: questions,
                answerOf: (_) => null,
                onChanged: (_, __) {},
                isFlagged: (_) => false,
                onFlag: (_) {},
                enabled: true,
                current: current,
                jumps: jumps,
              ),
            ],
            bottomBar: const Text('BAR'),
          ),
          size,
        );
    double top(int i) => tester.getTopLeft(find.text('问题$i？')).dy;

    await tester.pumpWidget(at(0, 0));
    await tester.pumpAndSettle();
    expect(top(0), greaterThan(700), reason: 'the page opens at the story');

    await tester.pumpWidget(at(2, 1));
    await tester.pumpAndSettle();
    expect(top(2), inInclusiveRange(0, 200));

    // Scrolled away, then the same number again.
    await tester.drag(page('play-main', 0), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(top(2), greaterThan(400));
    await tester.pumpWidget(at(2, 2));
    await tester.pumpAndSettle();
    expect(top(2), inInclusiveRange(0, 200));

    // Opened straight at a question of the story.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(at(3, 0));
    await tester.pumpAndSettle();
    expect(find.text('问题3？').hitTestable(), findsOneWidget);
  });

  testWidgets('the picture shows for every type; no keyboard by itself on a phone',
      (tester) async {
    const size = Size(400, 1600);
    await sized(tester, size);
    for (final type in ExerciseType.values) {
      await tester.pumpWidget(app(
        SingleChildScrollView(
          child: QuestionAnswerView(
            key: ValueKey(type),
            question: PlayQuestion(
              id: 'p-${type.name}',
              type: type,
              prompt: '我____你',
              options: const ['a', 'b'],
              segments: const ['我', '你'],
              imageUrl: 'https://example.com/a.png',
            ),
            answer: null,
            onChanged: (_) {},
          ),
        ),
        size,
      ));
      await tester.pump();
      expect(find.byType(Image), findsOneWidget, reason: type.name);
      expect(tester.testTextInput.isVisible, isFalse, reason: type.name);
    }
  });
}
