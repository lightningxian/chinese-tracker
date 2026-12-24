import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chinese_tracker/features/question_bank/exercise_book_check_screen.dart';
import 'package:chinese_tracker/features/question_bank/exercise_book_check_view_model.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_id.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/bank_usage.dart';
import 'package:chinese_tracker/services/exercise_book/exercise_book.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-24: the check page of the Exercise Book reader. Every text
// here is made up.
class _FakeSource implements ExerciseBookBankSource {
  final bank = <String, List<String>>{};
  final users = <String, BankUsage>{};
  final uploads = <String>[];
  final saves = <({List<QuestionBankItem> items, List<String> replaceIds})>[];

  bool offline = false;
  final failingPictures = <String>{};
  final failingCodes = <String>{};
  int uploadingNow = 0;
  int mostUploads = 0;
  Completer<void>? hold;

  List<String> get savedCodes =>
      [for (final s in saves) s.items.first.sheetCode!];

  @override
  Future<Map<String, List<String>>> inBank(List<String> codes) async {
    if (offline) throw StateError('No connection.');
    return {
      for (final c in codes)
        if (bank[c] != null) c: bank[c]!,
    };
  }

  @override
  Future<BankUsage> usage(String code, List<String> questionIds) async {
    expect(questionIds, bank[code]);
    return users[code] ?? const BankUsage();
  }

  @override
  Future<String> uploadPicture(Uint8List bytes, String name) async {
    uploadingNow++;
    if (uploadingNow > mostUploads) mostUploads = uploadingNow;
    await Future<void>.delayed(Duration.zero);
    uploadingNow--;
    if (failingPictures.contains(name)) throw StateError('Upload stopped.');
    uploads.add(name);
    return 'https://pictures/$name';
  }

  @override
  Future<void> saveSheet(
      List<QuestionBankItem> items, List<String> replaceIds) async {
    await hold?.future;
    final code = items.first.sheetCode!;
    if (failingCodes.contains(code)) throw StateError('Bank is busy.');
    saves.add((items: items, replaceIds: replaceIds));
  }
}

/// A picture of one dot.
final _dot = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

BookQuestion _q(
  ExerciseType type,
  ExerciseQuestion question, {
  int number = 1,
  bool noKey = false,
  String story = '',
  String section = '',
  Uint8List? picture,
}) =>
    BookQuestion(
      item: QuestionBankItem(
        id: '',
        ownerId: '',
        type: type,
        question: question.copyWith(
            prompt: story.isEmpty ? null : '$story\n\n${question.prompt}'),
        level: 'HSK 2',
        section: section,
        keyMissing: noKey,
      ),
      printedNumber: number,
      page: 3,
      story: story,
      text: question.prompt,
      picture: picture,
    );

const _words = ['苹果', '学校', '朋友', '昨天', '喜欢', '便宜'];

BookSheet _wordBox(String code) => BookSheet(
      code: code,
      title: 'Exercise Book 2-9 · Latihan Isi Kata ($code)',
      form: BookForm.wordBox,
      keyCount: 2,
      questions: [
        _q(ExerciseType.readingCloze,
            const ExerciseQuestion(prompt: '我____吃面条。', options: _words, correctIndex: 4)),
        _q(ExerciseType.readingCloze,
            const ExerciseQuestion(prompt: '他在____看书。', options: _words, correctIndex: 1)),
      ],
    );

const _story = '小猫每天在花园里睡觉。下雨的时候，它跑回家喝牛奶。';

final _stories = BookSheet(
  code: 'EB2-9-R1',
  title: 'Cerita 1',
  form: BookForm.stories,
  issues: const [
    BookIssue(BookIssueKind.missingAnswer, [1, 2]),
    BookIssue(BookIssueKind.leftOut, [4, 5, 6, 9]),
  ],
  questions: [
    for (final text in ['小猫在哪儿睡觉？', '小猫喝什么？'])
      _q(ExerciseType.multipleChoice,
          ExerciseQuestion(prompt: text, options: const ['花园', '牛奶', '家']),
          noKey: true, story: _story),
  ],
);

final _typed = BookSheet(
  code: 'EB2-9-T',
  title: 'Tes Kosakata',
  form: BookForm.vocabulary,
  questions: [
    _q(ExerciseType.typeHanzi,
        const ExerciseQuestion(prompt: 'kucing', keyword: 'māo', options: ['猫']),
        section: 'Bagian 1'),
    _q(ExerciseType.typePinyin, const ExerciseQuestion(prompt: '狗'),
        noKey: true, section: 'Bagian 2'),
  ],
);

final _order = BookSheet(
  code: 'EB2-9-O',
  title: 'Menyusun Kalimat',
  form: BookForm.wordOrder,
  questions: [
    _q(ExerciseType.composeSentences,
        const ExerciseQuestion(prompt: '', segments: ['茶', '喝', '猫', '不']),
        noKey: true),
  ],
);

BookSheet _pictures({int count = 2, bool withPictures = true}) => BookSheet(
      code: 'EB2-9-P',
      title: 'Buat Kalimat',
      form: BookForm.pictureSentence,
      questions: [
        for (var i = 0; i < count; i++)
          _q(ExerciseType.pictureSentence,
              ExerciseQuestion(prompt: '', keyword: _words[i % _words.length]),
              picture: withPictures && i != 1 ? _dot : null),
      ],
    );

ExerciseBook _book(List<BookSheet> sheets,
        {List<int> unread = const [], bool otherKey = false}) =>
    ExerciseBook(
      code: 'EB2-9',
      title: 'Exercise Book 2-9 · Campuran',
      level: 'HSK 2',
      form: BookForm.wordBox,
      sheets: sheets,
      unreadPages: unread,
      keyFromOtherBook: otherKey,
    );

const _homework = BankUsage(
  exercises: [BankUser(id: 'e1', name: 'Week 3 homework')],
  testCodes: [BankUser(id: 't1', name: 'CATS1')],
);

void main() {
  late _FakeSource source;
  setUp(() => source = _FakeSource());

  ExerciseBookCheckViewModel vmOf(List<BookSheet> sheets) =>
      ExerciseBookCheckViewModel(_book(sheets), 'owner1', source);

  group('view model', () {
    test('counts what is ticked and what has no answer', () async {
      final vm = vmOf([_wordBox('A'), _stories, _typed, _pictures()]);
      expect(vm.canSave, isFalse, reason: 'the bank is not checked yet');
      await vm.load();
      expect(vm.canSave, isTrue);
      expect(vm.questionCount, 8);
      expect(vm.answerCount, 3, reason: 'free writing is not counted');
      expect(vm.missingCount, 3);
      expect((vm.tickedSheets, vm.tickedQuestions, vm.tickedMissing), (4, 8, 3));
      vm.setTicked(1, false);
      expect((vm.tickedSheets, vm.tickedQuestions, vm.tickedMissing), (3, 6, 1));
      expect(vm.missingCount, 3);
      vm.tickAll(false);
      expect(vm.canSave, isFalse);
      vm.tickAll(true);
      expect(vm.tickedSheets, 4);
      expect(vm.dirty, isFalse);
    });

    test('a worksheet in the bank is replaced, one in use is locked', () async {
      source.bank.addAll({'A': ['q1', 'q2'], 'B': ['q3']});
      source.users['B'] = _homework;
      final vm = vmOf([_wordBox('A'), _wordBox('B'), _wordBox('C')]);
      await vm.load();
      expect([for (var s = 0; s < 3; s++) vm.bankCount(s)], [2, 1, 0]);
      expect(vm.usageOf(0), isNull);
      expect(vm.usageOf(1)!.names, 'Week 3 homework, CATS1');
      expect(vm.isTicked(1), isFalse);
      vm.setTicked(1, true);
      vm.tickAll(true);
      expect(vm.isTicked(1), isFalse);
      vm.setChoice(1, 0, 0);
      expect(vm.sheets[1].questions.first.item.question.correctIndex, 4);
      expect(await vm.save(), ['A', 'C']);
      expect([for (final s in source.saves) s.replaceIds], [<String>[], ['q1', 'q2']]);
    });

    test('a changed answer clears the missing key and the issue', () async {
      final vm = vmOf([_stories, _typed, _order]);
      await vm.load();
      expect(vm.issuesOf(0).toString(), '[missingAnswer[1, 2], leftOut[4, 5, 6, 9]]');
      vm.setChoice(0, 1, 2);
      final story = vm.sheets[0].questions[1].item;
      expect((story.keyMissing, story.question.correctIndex), (false, 2));
      expect(vm.issuesOf(0).first.numbers, [1]);
      vm.setChoice(0, 0, 0);
      expect(vm.issuesOf(0).single.kind, BookIssueKind.leftOut);

      vm.setAccepted(1, 1, 'gǒu / gou3 /');
      expect(vm.sheets[1].questions[1].item.question.options, ['gǒu', 'gou3']);
      expect(vm.textOf(1, 1), 'gǒu / gou3 /');
      expect(vm.missingIn(1), 0);
      vm.setAccepted(1, 1, '');
      expect(vm.missingIn(1), 1);

      vm.setOrder(2, 0, '猫不喝茶。/ 茶猫不喝');
      final order = vm.sheets[2].questions[0].item;
      expect(order.question.segments, ['猫', '不', '喝', '茶']);
      expect(order.question.altOrders, ['茶猫不喝']);
      expect((vm.missingIn(2), vm.orderIsWrong(2, 0)), (0, false));
      // Other words: no answer any more, and the words stay as printed.
      vm.setOrder(2, 0, '猫喝牛奶');
      expect((vm.missingIn(2), vm.orderIsWrong(2, 0)), (1, true));
      expect(vm.wordsOf(2, 0), ['茶', '喝', '猫', '不']);
      vm.setOrder(2, 0, '');
      expect((vm.missingIn(2), vm.orderIsWrong(2, 0)), (1, false));
      expect(vm.dirty, isTrue);
    });

    test('saves from the last to the first with level, owner, place and pictures', () async {
      final vm = vmOf([_pictures(count: 11), _wordBox('B')]);
      await vm.load();
      vm.level = 'HSK 3';
      expect(await vm.save(), ['EB2-9-P', 'B']);
      expect(source.savedCodes, ['B', 'EB2-9-P']);
      expect(source.uploads.length, 10);
      expect(source.mostUploads, 4);
      final items = source.saves.last.items;
      for (final (i, item) in items.indexed) {
        expect((item.ownerId, item.level, item.sheetIndex, item.sheetTitle),
            ('owner1', 'HSK 3', i, 'Buat Kalimat'));
        expect(item.question.imageUrl,
            i == 1 ? '' : 'https://pictures/EB2-9-P_${i + 1}.jpg');
      }
      expect((vm.saveDone, vm.saveTotal, vm.saving), (2, 2, false));
      expect(vm.dirty, isFalse);
    });

    test('after a failure the next press saves only the rest', () async {
      source.failingPictures.add('EB2-9-P_3.jpg');
      final vm = vmOf([_wordBox('C'), _pictures(count: 3), _wordBox('A')]);
      await vm.load();
      vm.setChoice(2, 0, 1);
      expect(await vm.save(), ['A']);
      expect(vm.failedSheet, 1);
      expect(vm.saveError, isStateError);
      expect(vm.isSaved(2), isTrue);
      expect(vm.canTick(2), isFalse);
      expect(vm.dirty, isFalse, reason: 'the edited worksheet is saved');
      expect((vm.tickedSheets, vm.saving), (2, false));

      source.failingPictures.clear();
      source.failingCodes.add('C');
      expect(await vm.save(), ['EB2-9-P', 'A']);
      expect(source.uploads, ['EB2-9-P_1.jpg', 'EB2-9-P_3.jpg'],
          reason: 'no picture is sent twice');
      expect(vm.failedSheet, 0);

      source.failingCodes.clear();
      expect(await vm.save(), ['C', 'EB2-9-P', 'A']);
      expect(source.savedCodes, ['A', 'EB2-9-P', 'C']);
      expect(vm.failedSheet, isNull);
    });

    test('a worksheet assigned meanwhile is not replaced', () async {
      source.bank['A'] = ['q1'];
      final vm = vmOf([_wordBox('B'), _wordBox('A')]);
      await vm.load();
      source.users['A'] = _homework;
      expect(await vm.save(), isEmpty);
      expect(source.saves, isEmpty);
      expect((vm.failedSheet, vm.saveError), (1, null));
      expect(vm.usageOf(1)!.names, contains('CATS1'));
      expect(vm.isTicked(1), isFalse);
      expect(await vm.save(), ['B']);
    });

    test('a failed check of the bank blocks saving until it works', () async {
      source.offline = true;
      final vm = vmOf([_wordBox('A')]);
      await vm.load();
      expect(vm.loadError, isStateError);
      expect(await vm.save(), isEmpty);
      expect(source.saves, isEmpty);
      source.offline = false;
      await vm.load();
      expect(vm.loadError, isNull);
      expect(await vm.save(), ['A']);
    });
  });

  test('numbers are shortened and every issue has words', () {
    expect(numberRanges([7, 1, 2, 3, 2]), '1-3, 7');
    for (final l in [AppLocalizationsEn(), AppLocalizationsId()]) {
      final texts = {
        for (final kind in BookIssueKind.values)
          issueText(l, BookIssue(kind, const [4, 5])),
      };
      expect(texts.length, BookIssueKind.values.length);
      // Only the extra task has no numbers.
      expect(texts.where((t) => !t.contains('4-5')), [l.bookCheckIssueExtraTask]);
    }
  });

  group('page', () {
    // What the page closed with; 'open' until then.
    late Object? result;

    Future<void> open(WidgetTester tester, ExerciseBook book,
        {double width = 1200, double height = 900, Locale locale = const Locale('en')}) async {
      tester.view.physicalSize = Size(width, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      result = 'open';
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.push(
              context,
              MaterialPageRoute<List<String>>(
                builder: (_) => ExerciseBookCheckScreen(
                    book: book, ownerId: 'owner1', source: source),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    final list = find.byType(Scrollable).first;
    Future<void> see(WidgetTester tester, Finder what) async {
      await tester.scrollUntilVisible(what, 200, scrollable: list);
      await tester.pumpAndSettle();
    }

    for (final width in [400.0, 900.0, 1200.0]) {
      for (final locale in const [Locale('en'), Locale('id')]) {
        testWidgets('shows every kind of worksheet at $width px in $locale',
            (tester) async {
          source.bank.addAll({'A': ['q1'], 'EB2-9-T': ['q2']});
          source.users['EB2-9-T'] = _homework;
          final sheets = [_wordBox('A'), _stories, _typed, _order, _pictures()];
          await open(tester, _book(sheets, unread: [12, 13], otherKey: true),
              width: width, locale: locale);
          // Open them from the last to the first, then walk through all.
          for (final sheet in sheets.reversed) {
            await see(tester, find.text(sheet.title));
            await tester.tap(find.text(sheet.title));
            await tester.pumpAndSettle();
            await tester.drag(list, const Offset(0, 5000));
            await tester.pumpAndSettle();
          }
          for (final what in [
            find.text('我____吃面条。'),
            find.text(_story),
            find.text('小猫喝什么？'),
            find.text('Bagian 2'),
            find.textContaining('茶 / 喝 / 猫 / 不'),
            find.byType(Image),
            find.byIcon(Icons.image_not_supported_outlined),
          ]) {
            await see(tester, what);
            expect(what, findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the top card says what was found', (tester) async {
      await open(tester, _book([_wordBox('A'), _stories]));
      expect(find.text('2 worksheets · 4 questions · 2 answers found'), findsOneWidget);
      expect(find.textContaining('2 questions still have no answer.'), findsOneWidget);
      expect(find.textContaining('not added, because the app has no question of this kind: 4-6, 9.'),
          findsOneWidget);
      expect(find.text('Add 2 worksheets (4 questions)'), findsOneWidget);
    });

    testWidgets('a teacher-marked book needs no key', (tester) async {
      await open(tester, _book([_pictures()]));
      expect(find.text('1 worksheet · 2 questions'), findsOneWidget);
      expect(find.text('A teacher marks these answers, so no key is needed.'), findsOneWidget);
    });

    testWidgets('tap a choice, save, and get the codes back', (tester) async {
      await open(tester, _book([_stories, _wordBox('B')]), height: 1600);
      await tester.tap(find.byTooltip('Show the questions').first);
      await tester.pumpAndSettle();
      expect(find.text('No answer yet'), findsNWidgets(2));
      await tester.tap(find.text('牛奶').at(0));
      await tester.pumpAndSettle();
      expect(find.text('No answer yet'), findsOneWidget);
      expect(find.text('Questions without a printed answer: 2.'), findsOneWidget);

      source.hold = Completer();
      await tester.tap(find.text('Add 2 worksheets (4 questions)'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Cancel')).onPressed, isNull);
      // The arrow does not leave in the middle of a save.
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      expect(result, 'open');
      source.hold!.complete();
      await tester.pumpAndSettle();
      expect(result, ['EB2-9-R1', 'B']);
      final first = source.saves.last.items.first;
      expect((first.question.correctIndex, first.keyMissing), (1, false));
    });

    testWidgets('a wrong word order says so', (tester) async {
      await open(tester, _book([_order]));
      await tester.tap(find.byTooltip('Show the questions'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '猫喝牛奶');
      await tester.pumpAndSettle();
      expect(find.text('Use exactly these words, each one once.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '猫不喝茶');
      await tester.pumpAndSettle();
      expect(find.text('Use exactly these words, each one once.'), findsNothing);
      expect(find.text('Every question has its answer.'), findsOneWidget);
    });

    testWidgets('leaving asks only when something was changed', (tester) async {
      await open(tester, _book([_stories]));
      await tester.tap(find.byTooltip('Show the questions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('花园').first);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
      await tester.pumpAndSettle();
      expect(result, isNull);

      await open(tester, _book([_stories]));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('unticked changes are not lost without asking', (tester) async {
      await open(tester, _book([_stories, _wordBox('B')]), height: 1600);
      await tester.tap(find.byTooltip('Show the questions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('牛奶').at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 1 worksheet (2 questions)'));
      await tester.pumpAndSettle();
      // The other worksheet is saved; the page asks before it closes.
      expect(source.savedCodes, ['B']);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(result, 'open');
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
      await tester.pumpAndSettle();
      expect(result, ['B']);
    });

    testWidgets('a failure is named; the back arrow brings the saved codes', (tester) async {
      source.failingCodes.add('B');
      await open(tester, _book([_wordBox('B'), _wordBox('A')]), width: 400);
      await tester.tap(find.text('Add 2 worksheets (4 questions)'));
      await tester.pumpAndSettle();
      expect(result, 'open');
      expect(find.textContaining('(B)” could not be saved: Bank is busy.'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Add 1 worksheet (2 questions)'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(result, ['A']);
    });

    testWidgets('a failed check of the bank can be tried again', (tester) async {
      source.offline = true;
      await open(tester, _book([_wordBox('A')]));
      expect(find.textContaining('No connection.'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      source.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
    });
  });
}
