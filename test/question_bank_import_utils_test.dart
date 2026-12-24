import 'dart:convert';
import 'dart:io';

import 'package:chinese_tracker/core/utils/question_import_utils.dart';
import 'package:chinese_tracker/core/utils/worksheet_answer_keys.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_import_utils.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_skill_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorksheetParseResult parse(String name) => QuestionImportUtils.parseWorksheet(
        File('test/fixtures/worksheets/$name.txt').readAsStringSync(),
      );

  test('compose items carry their sheet, order and tag, and stay distinct', () {
    final items = QuestionBankImportUtils.fromParseResult(
      result: parse('hsk3_compose'),
      ownerId: 'admin',
    );
    expect(items, hasLength(10));
    expect(items.first.tags, contains('300001-KLM'));
    expect(items.first.sheetCode, '300001-KLM');
    expect(items.first.sheetTitle, isNotEmpty);
    expect(
        items.map((i) => i.sheetIndex).toList(), List.generate(10, (i) => i));
    expect(items.first.skillCategory, ExerciseSkillCategory.typing);
    // No prompt on a compose item: the list shows the sentence instead.
    expect(items.first.displayText, '南方的 / 夏天 / 热极了');
    expect(items.map((i) => i.dedupeKey).toSet(), hasLength(10));

    // Importing the same sheet again adds nothing.
    final again = QuestionBankImportUtils.dedupeAgainstBank(items, items);
    expect(again.novel, isEmpty);
    expect(again.skipped, 10);
  });

  test('reading items keep the sheet code as a tag', () {
    final items = QuestionBankImportUtils.fromParseResult(
      result: parse('hsk3_reading_inline_options'),
      ownerId: 'admin',
    );
    expect(items, hasLength(7));
    expect(items.every((i) => i.tags.contains('310001-RDG')), isTrue);
    expect(items.every((i) => i.sheetCode == '310001-RDG'), isTrue);
    expect(items.first.skillCategory, ExerciseSkillCategory.reading);
  });

  test('the bundled sample set yields ten titled sheets in sheet order', () {
    final set = jsonDecode(
      File('assets/question_sets/contoh_latihan_soal.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final items =
        QuestionBankImportUtils.fromQuestionSet(set, ownerId: 'admin');
    final sheets = QuestionBankSheet.group(items);
    expect(sheets, hasLength(10));
    expect(sheets.every((s) => s.isSheet), isTrue);
    expect(sheets.every((s) => s.title != s.code), isTrue, reason: 'titled');
    final reading = sheets.singleWhere((s) => s.key == '310001-RDG');
    expect(reading.count, 7);
    expect(
        reading.items.map((i) => i.sheetIndex).toList(), [0, 1, 2, 3, 4, 5, 6]);
  });

  test('a bank groups into sheets and stand-alone questions', () {
    QuestionBankItem item(String id,
            {String? code, int? index, List<String> tags = const []}) =>
        QuestionBankItem(
          id: id,
          ownerId: 'admin',
          type: ExerciseType.multipleChoice,
          question: ExerciseQuestion(prompt: 'q$id', options: const ['a', 'b']),
          sheetCode: code,
          sheetIndex: index,
          tags: tags,
        );

    // Newest first, as the bank stream delivers them; the second question of
    // the sheet arrives before the first.
    final sheets = QuestionBankSheet.group([
      item('3', code: '310001-RDG', index: 1),
      item('4'),
      item('2', code: '310001-RDG', index: 0),
      // Imported before sheetCode existed: the code is only a tag.
      item('1', tags: ['300001-KLM', 'latihan']),
    ]);

    expect(
        sheets.map((s) => s.key).toList(), ['310001-RDG', null, '300001-KLM']);
    expect(sheets.first.items.map((i) => i.id).toList(), ['2', '3']);
    expect(sheets.first.title, '310001-RDG');
    expect(sheets[1].isSheet, isFalse);
    expect(sheets[1].title, 'q4');
    expect(sheets.last.tags, ['latihan']);
  });

  // 2026-12-24: a choice question whose answer was not read is flagged, it
  // is never saved with a silent "A".
  group('choice answers that were not read', () {
    List<QuestionBankItem> scan(String text) =>
        QuestionBankImportUtils.fromParseResult(
          result: QuestionImportUtils.parseWorksheet(text),
          ownerId: 'admin',
          scanned: true,
        );
    List<bool> flags(List<QuestionBankItem> items) {
      // Flagged questions block test codes and assignments, the others not.
      expect([for (final i in items) i.needsAnswer],
          [for (final i in items) i.keyMissing]);
      return [for (final i in items) i.keyMissing];
    }

    List<int> indexes(List<QuestionBankItem> items) =>
        [for (final i in items) i.question.correctIndex];

    const choices = '1. 他想喝什么？\nA. 茶\nB. 水 *\nC. 牛奶\n'
        '2. 她几点回家？\nA. 五点\nB. 六点\nC. 七点\n答案：C\n'
        '3. 书在哪儿？\nA. 桌子上\nB. 椅子上\nC. 床上\n'
        '4. 谁来了？\nA. 老师 ✓\nB. 学生\nC. 医生\n';

    test('multiple choice, scanned and pasted', () {
      for (final items in [
        scan(choices),
        QuestionBankImportUtils.fromPasteText(text: choices, ownerId: 'admin'),
      ]) {
        expect(items, hasLength(4));
        expect(flags(items), [false, false, true, false]);
        expect(indexes(items), [1, 2, 0, 0]);
        expect(items[1].question.options, ['五点', '六点', '七点']);
      }
    });

    test('an answer line past the last option is no answer', () {
      final items = scan('1. 他想喝什么？\nA. 茶\nB. 水\n答案：D\n'
          '2. 她几点回家？\nA. 五点\nB. 六点\nAnswer: B\n');
      expect(flags(items), [true, false]);
      expect(indexes(items), [0, 1]);
    });

    test('listening', () {
      final items = scan('听力 HSK 1\n听录音，选择正确的答案。\n$choices');
      expect(items.first.type, ExerciseType.listening);
      expect(flags(items), [false, false, true, false]);
    });

    test('true/false with and without a mark', () {
      final items = scan('判断对错 HSK 1\n1. 我有一只猫。（√）\n'
          '2. 他不会开车。（×）\n3. 明天是星期五。\n');
      expect(flags(items), [false, false, true]);
      expect(indexes(items), [0, 1, 0]);

      final star = scan('1. 我家有四口人。\n★ 他家人很多。（对）\n'
          '2. 今天下雨了。\n★ 今天天气很好。（ ）\n');
      expect(star, hasLength(2));
      expect(flags(star), [false, true]);
    });

    test('matching with and without letters', () {
      const text = 'LATIHAN SOAL HSK 3\nA. 我坐地铁去公司。\nB. 他是我弟弟。\n'
          'C. 好的，谢谢你。\n1. 你怎么去上班？（A）\n2. 那个人是谁？（ ）\n'
          '3. 我来帮你吧。（C）\n';
      for (final items in [
        scan(text),
        QuestionBankImportUtils.fromPasteText(
            text: text, ownerId: 'admin', type: ExerciseType.matching),
      ]) {
        expect(items.first.type, ExerciseType.matching);
        expect(flags(items), [false, true, false]);
        expect(indexes(items), [0, 0, 2]);
      }
    });

    test('word bank: a letter, the word, nothing, a word not in the bank', () {
      const text = 'HSK 2 选词填空\nA. 但是  B. 因为  C. 一起  D. 非常\n'
          '1. 我们（C）去吧。\n2. 他（非常）高兴。\n3. 我累了，（ ）很开心。\n'
          '4. 你（马上）来吧。\n';
      for (final items in [
        scan(text),
        QuestionBankImportUtils.fromPasteText(
            text: text, ownerId: 'admin', type: ExerciseType.readingCloze),
      ]) {
        expect(items.first.type, ExerciseType.readingCloze);
        expect(flags(items), [false, false, true, true]);
        expect(indexes(items), [2, 3, 0, 0]);
      }
    });

    test('several word banks: the answer is looked up in its own list', () {
      final result = QuestionImportUtils.parseWorksheet('选词填空\n'
          'A. 但是  B. 因为  C. 一起\n1. 我们（C）去吧。\n2. 他来了，（ ）我走了。\n'
          'A. 苹果  B. 电影  C. 衣服\n3. 我想看（电影）。对吗？\n4. 她买了（ ）。真好。\n');
      expect(result.suggestedType, ExerciseType.multipleChoice);
      expect(result.detectionSummary, contains('Answers are not on the sheet'));
      final items = QuestionBankImportUtils.fromParseResult(
          result: result, ownerId: 'admin', scanned: true);
      expect(items[2].question.options, ['苹果', '电影', '衣服']);
      expect(flags(items), [false, true, false, true]);
      expect(indexes(items), [2, 0, 1, 0]);
    });

    test('typed and written forms are not flagged as choices', () {
      final typed = QuestionBankImportUtils.fromParseResult(
          result: parse('hsk3_type_hanzi_from_pinyin'), ownerId: 'admin');
      expect(typed.every((i) => !i.keyMissing && i.needsAnswer), isTrue);
      final written = QuestionBankImportUtils.fromParseResult(
          result: parse('hsk4_picture_keyword'), ownerId: 'admin');
      expect(written.every((i) => !i.keyMissing && !i.needsAnswer), isTrue);
    });

    test('a stored key clears the flag; the sample set has none', () {
      final set = jsonDecode(
        File(WorksheetAnswerKeys.assetPath).readAsStringSync(),
      ) as Map<String, dynamic>;
      final keys = WorksheetAnswerKeys(set);
      for (final name in [
        'hsk2_cloze_lettered_bank_pinyin',
        'hsk2_true_false_star_pinyin',
        'hsk3_reading_inline_options',
        'hsk5_match_vocab_sentences',
      ]) {
        final parsed = parse(name);
        List<QuestionBankItem> items(WorksheetParseResult r) =>
            QuestionBankImportUtils.fromParseResult(
                result: r, ownerId: 'admin', scanned: true);
        expect(items(parsed).every((i) => i.keyMissing), isTrue, reason: name);
        expect(items(keys.apply(parsed).result).any((i) => i.needsAnswer),
            isFalse,
            reason: name);
      }
      expect(
          QuestionBankImportUtils.fromQuestionSet(set, ownerId: 'admin')
              .any((i) => i.keyMissing),
          isFalse);
    });

    test('a choice question without options takes answer and options', () {
      final keys = WorksheetAnswerKeys({
        'items': [
          {
            'set': '110001-RDG',
            'question': {
              'prompt': '他想喝什么？',
              'options': ['茶', '水'],
              'correctIndex': 1,
            },
          },
        ],
      });
      final keyed = keys.apply(const WorksheetParseResult(
        suggestedType: ExerciseType.multipleChoice,
        detectionSummary: '',
        sheetCode: '110001-RDG',
        mcQuestions: [ParsedMcQuestion(prompt: '他想喝什么？')],
      ));
      final q = keyed.result.mcQuestions.single;
      expect((q.options[q.correctIndex], q.answerKnown), ('水', true));
    });
  });

  group('an answer that is not sure stays unknown', () {
    List<(String, bool)> read(String text) => [
          for (final q in QuestionImportUtils.parseWorksheet(text).mcQuestions)
            (q.options[q.correctIndex], q.answerKnown),
        ];

    test('blanks spread unevenly over two word lists', () {
      final r = QuestionImportUtils.parseWorksheet('选词填空\n'
          'A. 但是 B. 因为 C. 一起\n1. 我想去，（A）没有时间。\n2. （B）下雨，我不去。\n'
          'A. 苹果 B. 电影 C. 衣服\n3. 我想看（B）吗？\n4. 她买了（C）给我。\n5. 我吃（A）。');
      expect(r.mcQuestions.length, 5);
      expect(r.mcQuestions.any((q) => q.answerKnown), isFalse);
    });

    test('a letter when an option line was missed', () {
      expect(
          read('1. 他想喝什么？\nA. 茶\nC. 牛奶\nD. 水\n答案：C\n'
              '2. 他是谁？\nA. 老师\nB. 学生\nC. 医生\n答案：B'),
          [('茶', false), ('学生', true)]);
    });

    test('a star, a tick and an answer line under short blanks are read', () {
      expect(
          read('1. 他（ ）我高。\nA. 比\nB. 把 *\nC. 被\n'
              '2. 我（ ）去过北京。\nA. 没\nB. 不\nC. 别\n答案：A\n'
              '3. 她（ ）忙。\nA. 很\nB. 太\nC. 都 ✓'),
          [('把', true), ('没', true), ('都', true)]);
    });

    test('a printed letter answers a matching line and leaves its text', () {
      final r = QuestionImportUtils.parseWorksheet('连线\n'
          'A. 我去机场接他。\nB. 他是老师。\nC. 今天下雨。\n'
          '1. 他是谁？（B）\n2. 你去哪儿？（A）\n3. 天气怎么样？（C）');
      expect([
        for (final q in r.matchingQuestions)
          (q.prompt, q.correctIndex, q.answerKnown)
      ], [
        ('他是谁？', 1, true),
        ('你去哪儿？', 0, true),
        ('天气怎么样？', 2, true),
      ]);
    });
  });
}
