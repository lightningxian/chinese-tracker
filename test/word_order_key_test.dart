import 'package:chinese_tracker/core/utils/answer_key_parser.dart';
import 'package:chinese_tracker/core/utils/answer_sheet_parser.dart';
import 'package:chinese_tracker/core/utils/question_import_utils.dart';
import 'package:chinese_tracker/features/question_bank/answer_sheet_check.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_ai_import_utils.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_draft.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_import_utils.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_text.dart';
import 'package:chinese_tracker/features/question_bank/sheet_answer_key.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/hsk_paper_draft.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-22: a scanned word order without its order is flagged, and
// a word order may have more than one right sentence.
void main() {
  final l = AppLocalizationsEn();
  const parts = ['我', '明天', '去', '北京'];

  QuestionBankItem order({
    List<String> segments = parts,
    List<String> also = const [],
    bool keyMissing = false,
  }) =>
      QuestionBankItem(
        id: 'w',
        ownerId: 'o',
        type: ExerciseType.composeSentences,
        question: ExerciseQuestion(prompt: '', segments: segments, altOrders: also),
        sheetCode: 'H4',
        keyMissing: keyMissing,
      );
  QuestionBankSheet sheetOf(QuestionBankItem item) =>
      QuestionBankSheet(key: 'H4', items: [item]);

  SheetAnswerKeyPlan typed(QuestionBankItem item, String text) =>
      SheetAnswerKeyPlan.of(sheetOf(item),
          choices: const {}, written: AnswerKeyParser.parseWritten(text));

  group('scan', () {
    HskPaperDraft paper({required bool orderSet}) => HskPaperDraft(
          code: 'H41001',
          level: 4,
          slots: [
            HskSlot(
                number: 86,
                skill: 'writing',
                form: HskForm.reorder,
                page: 1,
                segments: ['去', '我', '北京', '明天'])
              ..orderSet = orderSet,
          ],
        );
    QuestionBankItem saved(HskPaperDraft d) =>
        QuestionBankAiImportUtils.toBankItems(d.toAiWorksheet(const {}),
                ownerId: 'o', imageUrls: const {}, fileName: 'x.pdf')
            .single;

    test('a word order nobody put in order is saved without its answer', () {
      final open = saved(paper(orderSet: false));
      expect(open.keyMissing, isTrue);
      expect(sheetOf(open).missingAnswerNumbers, [86]);
      expect(SheetAnswerKeyPlan.keyFor(open), isNull);
      expect(open.toMap()['keyMissing'], isTrue);

      final done = saved(paper(orderSet: true));
      expect(done.keyMissing, isFalse);
      expect(sheetOf(done).missingAnswerNumbers, isEmpty);
    });

    test('the review of a scan counts it as missing', () {
      final summary = QuestionBankAiImportUtils.summarize(
          paper(orderSet: false).toAiWorksheet(const {}),
          pictures: 0);
      expect(summary.missingKeys, 1);
    });

    test('the older scanner flags what has no key; pasted text is in order', () {
      const result = WorksheetParseResult(
        suggestedType: ExerciseType.composeSentences,
        detectionSummary: '',
        composeQuestions: [
          ParsedComposeQuestion(segments: parts),
          ParsedComposeQuestion(segments: parts, orderKnown: true),
        ],
      );
      List<bool> flags({required bool scanned}) => [
            for (final i in QuestionBankImportUtils.fromParseResult(
                result: result, ownerId: 'o', scanned: scanned))
              i.keyMissing,
          ];
      expect(flags(scanned: true), [true, false]);
      expect(flags(scanned: false), [false, false]);
    });
  });

  group('pasted sentence ordering', () {
    List<QuestionBankItem> paste({String key = ''}) =>
        QuestionBankImportUtils.fromPasteText(
          ownerId: 'o',
          type: ExerciseType.composeSentences,
          text: '1.\nA. 所以他没有来上课\nB. 昨天他生病了\nC. 老师打电话问他\n$key'
              '2.\nA. 然后去公园跑步\nB. 我每天早上六点起床\nC. 最后回家吃早饭\n$key',
        );

    test('without a key line the printed order is not the answer', () {
      final items = paste();
      expect(items, hasLength(2));
      expect(items.first.question.segments.first, '所以他没有来上课');
      expect([for (final i in items) i.needsAnswer], [true, true]);
    });

    test('with a key line it is', () {
      final items = paste(key: '答案：BAC\n');
      expect(items, hasLength(2));
      expect(items.first.question.segments.first, '昨天他生病了');
      expect([for (final i in items) i.keyMissing], [false, false]);
    });

    test('typed word / word lines stay in the order they were typed', () {
      final items = QuestionBankImportUtils.fromPasteText(
        ownerId: 'o',
        type: ExerciseType.composeSentences,
        text: '1. 我 / 明天 / 去 / 北京\n2. 他 / 是 / 我的 / 老师',
      );
      expect(items, hasLength(2));
      expect([for (final i in items) i.keyMissing], [false, false]);
    });
  });

  group('Answer key', () {
    test('A / B sets the order and the other right sentence', () {
      final plan = typed(order(segments: ['去', '我', '北京', '明天'], keyMissing: true),
          '1 我明天去北京。 / 明天我去北京。');
      expect(plan.fields['w'], {
        'question.segments': parts,
        'question.altOrders': ['明天我去北京。'],
      });
      expect(plan.notMatched, isEmpty);
    });

    test('a sentence with other words changes nothing', () {
      final plan = typed(order(), '1 我明天去北京 / 我明天去上海');
      expect(plan.fields, isEmpty);
      expect(plan.notMatched, [1]);
    });

    test('the box opens with both, and taking one out removes it', () {
      final item = order(also: const ['明天我去北京']);
      expect(SheetAnswerKeyPlan.keyText(sheetOf(item)), '1 我明天去北京 / 明天我去北京');
      expect(typed(item, '1 我明天去北京').fields['w'],
          {'question.segments': parts, 'question.altOrders': <String>[]});
    });

    test('a repeat of the first sentence is not another order', () {
      final key = AnswerKeyParser.wordOrder(parts, '我明天去北京 / 我明天，去北京。')!;
      expect(key.also, isEmpty);
    });
  });

  group('answer sheet', () {
    AnswerSheetRow row(QuestionBankItem item, String line) =>
        AnswerSheetCheck.match(sheetOf(item), AnswerSheetParser.parse(line)).single;

    test('the printed order of a flagged question is still a new key', () {
      final item = order(keyMissing: true);
      final r = row(item, '1. 我明天去北京。');
      expect(r.verdict.status, AnswerSheetStatus.changed);
      expect(AnswerSheetCheck.plan(sheetOf(item), [r]).fields['w'],
          {'question.segments': parts});
    });

    test('one of the right orders reads as the key it has', () {
      final item = order(also: const ['明天我去北京']);
      expect(row(item, '1. 我明天去北京。').verdict.status, AnswerSheetStatus.same);
      expect(row(item, '1. 明天我去北京。').verdict.status, AnswerSheetStatus.same);
    });

    test('A / B on the sheet adds the second order; typed ones stay', () {
      final item = order();
      final two = row(item, '1. 我明天去北京。/ 明天我去北京。');
      expect(AnswerSheetCheck.plan(sheetOf(item), [two]).fields['w'], {
        'question.segments': parts,
        'question.altOrders': ['明天我去北京。'],
      });

      final wrongKey = order(
          segments: ['去', '我', '北京', '明天'], also: const ['明天我去北京']);
      final r = row(wrongKey, '1. 我明天去北京。');
      expect(AnswerSheetCheck.plan(sheetOf(wrongKey), [r]).fields['w'], {
        'question.segments': parts,
        'question.altOrders': ['明天我去北京'],
      });
    });

    test('other words need a look', () {
      expect(row(order(), '1. 我明天去北京 / 我去上海').verdict.issue,
          AnswerSheetIssue.wordsDoNotMatch);
    });
  });

  group('editor', () {
    test('keeps the other orders through load and save', () {
      final d = QuestionBankDraft.fromItem(order(also: const ['明天我去北京']));
      expect(d.otherOrders, '明天我去北京');
      expect(d.toQuestion().altOrders, ['明天我去北京']);
      expect(d.toItem(ownerId: 'o').question.toMap(ExerciseType.composeSentences)['altOrders'],
          ['明天我去北京']);
    });

    test('drops repeats, refuses other words, and sees the change', () {
      final d = QuestionBankDraft.fromItem(order());
      final before = d.signature();
      d.otherOrders = '我明天去北京。\n明天我去北京\n\n明天 我去北京。';
      expect(d.signature(), isNot(before));
      expect(d.toQuestion().altOrders, ['明天我去北京']);
      expect(d.validate(l), isNull);
      d.otherOrders = '明天我去上海';
      expect(d.validate(l), l.bankEditorOtherOrderWrong('明天我去上海'));
      d.changeType(ExerciseType.essay);
      expect(d.toQuestion().altOrders, isEmpty);
    });
  });

  test('the bank line says when there is no answer, and names other orders', () {
    expect(QuestionBankText.answerLine(l, order(keyMissing: true)),
        'Words: 我 / 明天 / 去 / 北京 · right order not set yet');
    expect(QuestionBankText.answerLine(l, order(also: const ['明天我去北京'])),
        'Order: 我 / 明天 / 去 / 北京 · also right: 明天我去北京');
    const choice = QuestionBankItem(
      id: 'c',
      ownerId: 'o',
      type: ExerciseType.multipleChoice,
      question: ExerciseQuestion(prompt: 'q', options: ['好', '坏']),
      keyMissing: true,
    );
    expect(QuestionBankText.answerLine(l, choice), 'A. 好   B. 坏   No answer yet');
  });
}
