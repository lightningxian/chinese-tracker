import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:chinese_tracker/features/admin/quiz_editor/quiz_editor_page.dart';
import 'package:chinese_tracker/features/admin/quiz_editor/quiz_editor_view_model.dart';
import 'package:chinese_tracker/features/admin/quiz_editor/quiz_word_import.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/services/quiz_admin_service.dart';
import 'package:chinese_tracker/services/quiz_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-21: the Quiz editor (words, import, rules).
class _FakeSource implements QuizAdminSource {
  final lists = <int, List<QuizWord>>{
    1: const [
      QuizWord(s: '爱', p: 'ài', i: ['Cinta'], m: ['to love']),
      QuizWord(s: '八', p: 'bā', i: ['Delapan'], m: []),
    ],
  };
  var version = 0;
  var rules = const QuizRules();
  final saves = <List<QuizWord>>[];
  bool failNext = false;

  @override
  Future<QuizWordList> load(int hsk) async => QuizWordList(
        hsk: hsk,
        words: lists[hsk] ?? const [],
        version: version,
        builtIn: version == 0,
        builtInCount: 2,
        counts: [QuizLevelCount(hsk: hsk, words: (lists[hsk] ?? const []).length, levels: 2)],
        rules: rules,
      );

  @override
  Future<int> saveWords(int hsk, List<QuizWord> words, {required int baseVersion}) async {
    if (failNext || baseVersion != version) {
      failNext = false;
      throw StateError('changed');
    }
    saves.add(words);
    lists[hsk] = words;
    return ++version;
  }

  @override
  Future<void> reset(int hsk, {required int baseVersion}) async => version = 0;

  @override
  Future<QuizRules> saveRules(QuizRules next) async => rules = next;
}

Uint8List _docx(List<String> paragraphs) {
  final body = paragraphs
      .map((p) => '<w:p><w:r><w:t xml:space="preserve">${const HtmlEscape().convert(p)}</w:t></w:r></w:p>')
      .join();
  final xml = '<?xml version="1.0" encoding="UTF-8"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>$body<w:tbl><w:tr><w:tc><w:p><w:r><w:t>好</w:t></w:r></w:p></w:tc>'
      '<w:tc><w:p><w:r><w:t>hǎo</w:t></w:r></w:p></w:tc>'
      '<w:tc><w:p><w:r><w:t>Baik</w:t></w:r></w:p></w:tc></w:tr></w:tbl></w:body></w:document>';
  final data = utf8.encode(xml);
  final archive = Archive()..addFile(ArchiveFile('word/document.xml', data.length, data));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('import', () {
    test('reads the centre format, merges a repeated word, skips the title', () {
      final r = QuizWordImport.parse('New HSK 1 Words\n'
          '爱 = ài → Cinta; Mencintai; Suka\n'
          '花 = huā → Bunga\n'
          '\n'
          '花 = huā → Menghabiskan\n'
          '吧 = ba -> (Partikel ajakan)\n'
          'oops = no arrow\n');
      expect(r.words.map((w) => w.s), ['爱', '花', '吧']);
      expect(r.words[0].i, ['Cinta', 'Mencintai', 'Suka']);
      expect(r.words[0].m, isNull, reason: 'no English given: the server adds it');
      expect(r.words[1].i, ['Bunga', 'Menghabiskan']);
      expect(r.skipped, ['New HSK 1 Words', 'oops = no arrow']);
    });

    test('reads spreadsheet columns, English kept', () {
      final r = QuizWordImport.parse('茶\tchá\tTeh\ttea\n车\tchē\tMobil');
      expect(r.words[0].m, ['tea']);
      expect(r.words[1].m, isNull);
    });

    test('reads a Word file: paragraphs and table rows', () {
      final text = QuizWordImport.docxText(_docx(['New HSK 1 Words', '爱 = ài → Cinta', '八 = bā → Delapan']))!;
      final r = QuizWordImport.parse(text);
      expect(r.words.map((w) => '${w.s} ${w.p}'), ['爱 ài', '八 bā', '好 hǎo']);
      expect(r.skipped, ['New HSK 1 Words']);
      expect(QuizWordImport.docxText(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('rules', () {
    test('ranges', () {
      expect(const QuizRules().problem, isNull);
      expect(const QuizRules(perLevel: 0).problem, 'perLevel');
      expect(const QuizRules(questions: 31).problem, 'questions');
      expect(const QuizRules(questions: 8, pass: 9).problem, 'pass');
      expect(const QuizRules(examEvery: 1).problem, 'examEvery');
    });

    test('the level of each word follows levelInfo in functions/quiz.js', () {
      const r = QuizRules();
      // 9 learning levels of 5 words, then level 10 is the exam.
      expect([0, 4, 5, 44, 45, 49, 90].map(r.levelOfWord), [1, 1, 2, 9, 11, 11, 21]);
      const small = QuizRules(perLevel: 3, examEvery: 3);
      expect([0, 3, 6, 9, 12].map(small.levelOfWord), [1, 2, 4, 5, 7]);
    });

    test('stars and exams follow the rules', () {
      expect(quizIsExam(10, 34), isTrue);
      expect(quizIsExam(5, 34, every: 5), isTrue);
      expect(quizIsExam(10, 34, every: 6), isFalse);
      expect([60, 70, 80, 100].map((s) => quizStars(s)), [0, 1, 2, 3]);
      expect([75, 80, 90, 100].map((s) => quizStars(s, pass: 80)), [0, 1, 2, 3]);
      expect(quizMeaningLanguage('id_ID'), 'id');
      expect(quizMeaningLanguage('en'), 'en');
      expect(quizMeaningLanguage(null), 'en');
    });
  });

  group('view model', () {
    test('search by pinyin without tones, meaning or Chinese', () async {
      final vm = QuizEditorViewModel(_FakeSource());
      await vm.open(1);
      vm.search('ai');
      expect(vm.shown.map((e) => e.$2.s), ['爱']);
      vm.search('delapan');
      expect(vm.shown.single.$1, 1);
      vm.search('八');
      expect(vm.shown.single.$2.p, 'bā');
      expect(vm.missingEnglish, 1);
    });

    test('without English filter and pages of 50', () async {
      final src = _FakeSource();
      src.lists[2] = [
        for (var n = 0; n < 120; n++) QuizWord(s: '字', p: 'zì', i: ['Huruf $n'], m: n % 4 == 0 ? const [] : ['char $n']),
      ];
      final vm = QuizEditorViewModel(src);
      await vm.open(2);
      expect((vm.pageCount, vm.pageRows.length, vm.missingEnglish), (3, 50, 30));
      vm.setPage(2);
      expect(vm.pageRows.first.$1, 100);
      vm.setOnlyNoEnglish(true);
      expect((vm.page, vm.shown.length, vm.pageCount), (0, 30, 1));
      expect(vm.shown.every((r) => !r.$2.hasEnglish), isTrue);
      // A save reopens the level: the filter stays.
      await vm.saveWord(0, const QuizWord(s: '字', p: 'zì', i: ['Huruf 0'], m: ['character']));
      expect((vm.onlyNoEnglish, vm.shown.length), (true, 29));
      await vm.open(1);
      expect(vm.onlyNoEnglish, isFalse);
    });

    test('add, edit and delete save the whole list with the loaded version', () async {
      final src = _FakeSource();
      final vm = QuizEditorViewModel(src);
      await vm.open(1);
      await vm.saveWord(null, const QuizWord(s: '茶', p: 'chá', i: ['Teh'], m: ['tea']));
      expect(src.saves.last.map((w) => w.s), ['爱', '八', '茶']);
      expect(vm.list!.version, 1);
      await vm.saveWord(0, const QuizWord(s: '爱', p: 'ài', i: ['Cinta', 'Suka'], m: ['to love']));
      expect(vm.words.first.i, ['Cinta', 'Suka']);
      await vm.deleteWord(1);
      expect(vm.words.map((w) => w.s), ['爱', '茶']);
      expect(vm.list!.version, 3);
    });

    test("another admin's save in between: refused, nothing overwritten", () async {
      final src = _FakeSource();
      final vm = QuizEditorViewModel(src);
      await vm.open(1);
      src.version = 5; // saved elsewhere
      await expectLater(vm.deleteWord(0), throwsStateError);
      expect(src.saves, isEmpty);
      expect(vm.saving, isFalse);
    });

    test('rules and reset', () async {
      final src = _FakeSource()..version = 2;
      final vm = QuizEditorViewModel(src);
      await vm.open(1);
      await vm.saveRules(const QuizRules(perLevel: 6));
      expect(vm.rules.perLevel, 6);
      await vm.reset();
      expect(vm.list!.builtIn, isTrue);
    });
  });

  testWidgets('the page lists the words and edits one', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final src = _FakeSource();
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: QuizEditorPage(embedded: true, source: src)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('爱'), findsOneWidget);
    expect(find.text('Add English'), findsOneWidget);
    expect(find.text('All words (2)'), findsOneWidget);
    await tester.tap(find.text('Without English (1)'));
    await tester.pumpAndSettle();
    expect(find.text('爱'), findsNothing);
    expect(find.text('八'), findsOneWidget);
    await tester.tap(find.text('Add English'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'English meaning'), 'eight');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(src.saves.single[1].m, ['eight']);
    expect(find.text('Every word of this HSK level has an English meaning.'), findsOneWidget);
    await tester.tap(find.text('All words (2)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5 new words a level'), findsOneWidget);
    await tester.tap(find.text('爱'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Indonesian meaning'), 'Cinta; Sayang');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(src.saves.last.first.i, ['Cinta', 'Sayang']);
    expect(find.text('Cinta; Sayang'), findsOneWidget);
    // The row's own delete button asks first.
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(src.saves.last.map((w) => w.s), ['八']);
  });
}
