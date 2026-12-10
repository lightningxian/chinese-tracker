// Review 2026-12-10: the question bank editor's rules (load, build, checks,
// unsaved-changes signature), tested without widgets through QuestionBankDraft.
import 'package:chinese_tracker/features/question_bank/question_bank_draft.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_skill_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionBankItem _item(
  ExerciseType type,
  ExerciseQuestion q, {
  String id = 'q1',
  String? level = 'HSK 2',
  ExerciseSkillCategory? skill,
  ExerciseCategory category = ExerciseCategory.exercise,
  List<String> tags = const [],
  String? sheetCode,
  int? sheetIndex,
}) =>
    QuestionBankItem(
      id: id,
      ownerId: 'owner',
      type: type,
      question: q,
      skillCategory: skill,
      level: level,
      category: category,
      tags: tags,
      sheetCode: sheetCode,
      sheetIndex: sheetIndex,
    );

/// fromItem, then the editor's padding, then the saved question.
ExerciseQuestion _roundTrip(QuestionBankItem item) =>
    (QuestionBankDraft.fromItem(item)..ensureChoices()).toQuestion();

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  group('fromItem -> toQuestion round trip', () {
    test('multiple choice keeps choices, pictures, answer and media', () {
      const q = ExerciseQuestion(
        prompt: '他是谁？',
        options: ['老师', '学生', '医生'],
        optionImageUrls: ['a.png', '', 'c.png'],
        correctIndex: 2,
        imageUrl: 'img.png',
        audioUrl: 'aud.mp3',
        explanation: '因为…',
      );
      final item = _item(ExerciseType.multipleChoice, q,
          tags: const ['hsk2', 'food'], skill: ExerciseSkillCategory.reading);
      final d = QuestionBankDraft.fromItem(item);
      expect(d.tags, 'hsk2, food');
      expect(d.tagList, ['hsk2', 'food']);
      expect(d.options, ['老师', '学生', '医生']);
      expect(d.optionImageUrls, ['a.png', '', 'c.png']);
      expect(d.level, 'HSK 2');

      final out = _roundTrip(item);
      expect(out.prompt, q.prompt);
      expect(out.options, q.options);
      expect(out.optionImageUrls, q.optionImageUrls);
      expect(out.correctIndex, 2);
      expect(out.imageUrl, 'img.png');
      expect(out.audioUrl, 'aud.mp3');
      expect(out.explanation, '因为…');
      expect(d.validate(l), isNull);
    });

    test('text-only choices save no picture list; a picture-only choice is its letter', () {
      final d = QuestionBankDraft(
        prompt: ' Q ',
        options: ['  one ', '', '', 'four'],
        optionImageUrls: ['', '', 'pic.png', ''],
        correctIndex: 1,
      );
      final q = d.toQuestion();
      // The empty second choice is dropped; the picture choice becomes "B".
      expect(q.prompt, 'Q');
      expect(q.options, ['one', 'B', 'four']);
      expect(q.optionImageUrls, ['', 'pic.png', '']);

      final textOnly = QuestionBankDraft(
          prompt: 'Q', options: ['a', 'b'], optionImageUrls: ['', '']).toQuestion();
      expect(textOnly.optionImageUrls, isEmpty);
    });

    test('type the hanzi keeps the pinyin hint and accepted answers', () {
      const q = ExerciseQuestion(
        prompt: 'Write it',
        keyword: 'nǐ hǎo',
        options: ['你好', '妳好'],
      );
      final d = QuestionBankDraft.fromItem(_item(ExerciseType.typeHanzi, q));
      expect(d.keyword, 'nǐ hǎo');
      expect(d.lines, '你好\n妳好');
      expect(d.skill, ExerciseSkillCategory.typing,
          reason: 'no saved skill: the type decides');
      final out = d.toQuestion();
      expect(out.keyword, 'nǐ hǎo');
      expect(out.acceptedAnswers, ['你好', '妳好']);
      expect(out.prompt, 'Write it');
    });

    test('fill in the blanks keeps one answer per blank', () {
      const q = ExerciseQuestion(
        prompt: '我__去__。',
        options: ['要', '学校'],
      );
      final out = _roundTrip(_item(ExerciseType.fillBlanks, q));
      expect(out.prompt, q.prompt);
      expect(out.options, ['要', '学校']);
    });

    test('compose sentences keeps the parts in order', () {
      const q = ExerciseQuestion(prompt: '', segments: ['我', '喜欢', '茶']);
      final out = _roundTrip(_item(ExerciseType.composeSentences, q));
      expect(out.segments, ['我', '喜欢', '茶']);
      expect(out.options, isEmpty);
    });

    test('reading cloze keeps the word bank, answer and blank number', () {
      const q = ExerciseQuestion(
        prompt: '他（ ）去。',
        options: ['也', '都', '还'],
        correctIndex: 1,
        blankNumber: 3,
      );
      final d = QuestionBankDraft.fromItem(_item(ExerciseType.readingCloze, q));
      expect(d.blank, '3');
      final out = d.toQuestion();
      expect(out.options, ['也', '都', '还']);
      expect(out.correctIndex, 1);
      expect(out.blankNumber, 3);
    });

    test('essay keeps keywords, source text and minutes', () {
      const q = ExerciseQuestion(
        prompt: '写一篇短文',
        keywords: ['春节', '家人'],
        sourceText: '原文',
        sourceSeconds: 600,
      );
      final d = QuestionBankDraft.fromItem(_item(ExerciseType.essay, q));
      expect(d.keyword, '春节, 家人');
      expect(d.sourceMinutes, '10');
      final out = d.toQuestion();
      expect(out.keywords, ['春节', '家人']);
      expect(out.sourceText, '原文');
      expect(out.sourceSeconds, 600);
    });

    test('picture sentence keeps the required word', () {
      const q = ExerciseQuestion(prompt: '', keyword: '跑步', imageUrl: 'p.jpg');
      final out = _roundTrip(_item(ExerciseType.pictureSentence, q));
      expect(out.keyword, '跑步');
      expect(out.imageUrl, 'p.jpg');
    });

    test('a question with no level starts at the first HSK level', () {
      final d = QuestionBankDraft.fromItem(_item(
          ExerciseType.typePinyin, const ExerciseQuestion(prompt: '你'),
          level: null));
      expect(d.level, 'HSK 1');
    });
  });

  group('choices', () {
    test('a new choice question starts with four, a loaded one keeps two', () {
      expect((QuestionBankDraft()..ensureChoices()).options, hasLength(4));
      final two = QuestionBankDraft(options: ['a', 'b'])..ensureChoices();
      expect(two.options, ['a', 'b']);
      expect(two.optionImageUrls, ['', '']);
      final one = QuestionBankDraft(options: ['a'])..ensureChoices();
      expect(one.options, ['a', '']);
    });

    test('changing the type resets the skill to the type', () {
      final d = QuestionBankDraft(skill: ExerciseSkillCategory.reading)
        ..changeType(ExerciseType.listening);
      expect(d.type, ExerciseType.listening);
      expect(d.skill, ExerciseSkillCategory.listening);
    });
  });

  group('validate', () {
    test('multiple choice: question, two choices, correct choice filled', () {
      expect(
          QuestionBankDraft(options: ['a', 'b']).validate(l),
          l.bankEditorEnterQuestion);
      expect(
          QuestionBankDraft(prompt: 'Q', options: ['a', '', '']).validate(l),
          l.bankEditorNeedTwoChoices);
      expect(
          QuestionBankDraft(
                  prompt: 'Q', options: ['a', 'b', ' '], optionImageUrls: ['', '', ''],
                  correctIndex: 2)
              .validate(l),
          l.bankEditorCorrectEmpty);
      // A picture alone is a filled choice.
      expect(
          QuestionBankDraft(
                  prompt: 'Q', options: ['a', 'b', ''],
                  optionImageUrls: ['', '', 'x.png'], correctIndex: 2)
              .validate(l),
          isNull);
    });

    test('matching and cloze need the question and two words', () {
      final d = QuestionBankDraft(type: ExerciseType.matching, lines: '甲\n乙');
      expect(d.validate(l), l.bankEditorEnterQuestion);
      d
        ..prompt = 'Q'
        ..lines = ' 甲 \n\n';
      expect(d.validate(l), l.bankEditorNeedTwoWords);
      d.lines = '甲\n乙';
      expect(d.validate(l), isNull);
    });

    test('compose needs two parts', () {
      final d = QuestionBankDraft(type: ExerciseType.composeSentences, lines: '我');
      expect(d.validate(l), l.bankEditorNeedTwoParts);
      d.lines = '我\n好';
      expect(d.validate(l), isNull);
    });

    test('type the hanzi needs the pinyin and an accepted answer', () {
      final d = QuestionBankDraft(type: ExerciseType.typeHanzi);
      expect(d.validate(l), l.bankEditorEnterPinyin);
      d.keyword = 'hǎo';
      expect(d.validate(l), l.bankEditorNeedAccepted);
      d.lines = '好';
      expect(d.validate(l), isNull);
    });

    test('type the pinyin needs the word and an accepted answer', () {
      final d = QuestionBankDraft(type: ExerciseType.typePinyin);
      expect(d.validate(l), l.bankEditorEnterQuestion);
      d.prompt = '好';
      expect(d.validate(l), l.bankEditorNeedAccepted);
    });

    test('picture sentence needs the word; essay needs the task', () {
      expect(QuestionBankDraft(type: ExerciseType.pictureSentence).validate(l),
          l.bankEditorEnterKeyword);
      expect(QuestionBankDraft(type: ExerciseType.essay).validate(l),
          l.bankEditorEnterQuestion);
    });

    test('fill in the blanks needs blanks and one answer per blank', () {
      final d = QuestionBankDraft(type: ExerciseType.fillBlanks, prompt: '我去。');
      expect(d.validate(l), l.bankEditorNeedBlanks);
      d
        ..prompt = '我__去__。'
        ..lines = '要';
      expect(d.validate(l), l.bankEditorBlankCountMismatch(2));
      d.lines = '';
      expect(d.validate(l), isNull, reason: 'answers may be typed later');
      d.lines = '要\n学校';
      expect(d.validate(l), isNull);
    });
  });

  group('signature', () {
    test('stable when nothing changes, different when a field changes', () {
      final item = _item(
        ExerciseType.multipleChoice,
        const ExerciseQuestion(prompt: 'Q', options: ['a', 'b']),
      );
      final a = (QuestionBankDraft.fromItem(item)..ensureChoices()).signature();
      final b = (QuestionBankDraft.fromItem(item)..ensureChoices()).signature();
      expect(a, b);

      final edits = <void Function(QuestionBankDraft)>[
        (d) => d.prompt = 'Q2',
        (d) => d.tags = 'x',
        (d) => d.explanation = 'why',
        (d) => d.correctIndex = 1,
        (d) => d.level = 'HSK 3',
        (d) => d.category = ExerciseCategory.quiz,
        (d) => d.imageUrl = 'i.png',
        (d) => d.optionImageUrls[0] = 'o.png',
        (d) => d.options = ['a', 'c'],
        (d) => d.changeType(ExerciseType.listening),
      ];
      for (final (i, edit) in edits.indexed) {
        final d = QuestionBankDraft.fromItem(item)..ensureChoices();
        edit(d);
        expect(d.signature(), isNot(a), reason: 'edit $i');
      }
    });
  });

  group('sheets', () {
    final sheetItems = [
      _item(ExerciseType.matching,
          const ExerciseQuestion(prompt: '1', options: ['甲', '乙']),
          id: 's1', sheetCode: 'W1', sheetIndex: 0,
          category: ExerciseCategory.quiz, tags: const ['W1', 'food'],
          skill: ExerciseSkillCategory.reading, level: 'HSK 3'),
      _item(ExerciseType.matching,
          const ExerciseQuestion(prompt: '2', options: ['甲', '乙', '丙']),
          id: 's2', sheetCode: 'W1', sheetIndex: 4,
          category: ExerciseCategory.quiz, tags: const ['W1', 'food'],
          level: 'HSK 3'),
    ];
    final sheet = QuestionBankSheet(key: 'W1', items: sheetItems);

    test('a new question starts from the sheet and copies its word bank', () {
      final d = QuestionBankDraft.forSheet(sheet);
      expect(d.type, ExerciseType.matching);
      expect(d.level, 'HSK 3');
      expect(d.category, ExerciseCategory.quiz);
      expect(d.skill, ExerciseSkillCategory.reading);
      expect(d.tags, 'food', reason: 'the sheet code is not a tag');
      expect(d.lines, '甲\n乙');
    });

    test('a new question goes last on the sheet', () {
      expect(QuestionBankDraft.nextSheetIndex(sheet), 5);
      expect(QuestionBankDraft.nextSheetIndex(null), isNull);
      final item = (QuestionBankDraft.forSheet(sheet)..prompt = 'new')
          .toItem(ownerId: 'owner', sheet: sheet);
      expect(item.id, '');
      expect(item.sheetCode, 'W1');
      expect(item.sheetIndex, 5);
      expect(item.tags, ['food']);
      expect(item.question.prompt, 'new');
    });

    test('an edited question keeps its id, place and usage', () {
      final existing = sheetItems[0];
      final d = QuestionBankDraft.fromItem(existing)..lines = '甲\n乙\n丁';
      final item = d.toItem(ownerId: 'owner', existing: existing, sheet: sheet);
      expect(item.id, 's1');
      expect(item.sheetIndex, 0);
      expect(item.question.options, ['甲', '乙', '丁']);
    });

    test('word bank changes go to the siblings that differ', () {
      final d = QuestionBankDraft.fromItem(sheetItems[0])..lines = '甲\n乙\n丙';
      final q = d.toQuestion();
      // s2 already holds the new bank; s1 is the one being saved.
      expect(
          d.staleWordBankIds(sheet: sheet, existingId: 's1', question: q),
          isEmpty);
      d.lines = '甲\n丁';
      expect(
          d.staleWordBankIds(
              sheet: sheet, existingId: 's1', question: d.toQuestion()),
          ['s2']);
      expect(
          d.staleWordBankIds(sheet: null, existingId: 's1', question: q),
          isEmpty);
      d.changeType(ExerciseType.multipleChoice);
      expect(
          d.staleWordBankIds(sheet: sheet, existingId: 's1', question: q),
          isEmpty,
          reason: 'no word bank for this type');
    });
  });

  test('an answer past the last choice is refused, not a crash', () {
    final d = QuestionBankDraft(
        prompt: 'Which?', options: ['a', 'b'], correctIndex: 5);
    expect(d.validate(l), l.bankEditorCorrectEmpty);
  });
}
