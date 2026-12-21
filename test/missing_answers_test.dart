import 'package:chinese_tracker/features/question_bank/sheet_answer_key.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_skill_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-21: papers without a recording or an answer sheet.
void main() {
  QuestionBankItem item(
    String id, {
    ExerciseType type = ExerciseType.multipleChoice,
    ExerciseQuestion question =
        const ExerciseQuestion(prompt: 'q', options: ['A', 'B', 'C'], correctIndex: 0),
    ExerciseSkillCategory skill = ExerciseSkillCategory.reading,
    String? section,
    bool keyMissing = false,
  }) =>
      QuestionBankItem(
        id: id,
        ownerId: 'o',
        type: type,
        question: question,
        skillCategory: skill,
        category: ExerciseCategory.hskSimulation,
        sheetCode: 'H5',
        section: section,
        keyMissing: keyMissing,
      );

  test('a reading paper needs no recording; a listening one does', () {
    final reading = QuestionBankSheet(key: 'H5', items: [item('a'), item('b')]);
    expect(reading.missingRecording, isFalse);
    final listening = QuestionBankSheet(
        key: 'H5', items: [item('a', skill: ExerciseSkillCategory.listening), item('b')]);
    expect(listening.missingRecording, isTrue);
    final byHeading =
        QuestionBankSheet(key: 'H5', items: [item('a', section: '一、听力 · 第一部分')]);
    expect(byHeading.missingRecording, isTrue);
  });

  test('questions without their answer are counted by number', () {
    final sheet = QuestionBankSheet(key: 'H5', items: [
      item('a'),
      item('b', keyMissing: true),
      item('c', type: ExerciseType.essay, keyMissing: true),
      item('d',
          type: ExerciseType.typeHanzi,
          question: const ExerciseQuestion(prompt: 'x', keyword: 'chang')),
      item('e',
          type: ExerciseType.composeSentences,
          question: const ExerciseQuestion(prompt: '', segments: ['我', '是'])),
    ]);
    expect(sheet.missingAnswerNumbers, [2, 4]);
  });

  test('a flagged first choice is not shown as the key, and setting it clears the flag', () {
    final flagged = item('b', keyMissing: true);
    expect(SheetAnswerKeyPlan.keyFor(flagged), isNull);
    final sheet = QuestionBankSheet(key: 'H5', items: [item('a'), flagged]);
    // "2 A" is the stored index, but the question had no answer: it is written.
    final plan = SheetAnswerKeyPlan.of(sheet, choices: {1: 0, 2: 0}, written: const {});
    expect(plan.indexes, {'b': 0});
  });

  test('a question left out does not move the answers after it', () {
    // Paper 68, 69, 71: 70 was left out while proofreading.
    final sheet = QuestionBankSheet(key: 'H5', items: [
      for (final n in [68, 69, 71])
        QuestionBankItem(
          id: 'q$n',
          ownerId: 'o',
          type: ExerciseType.multipleChoice,
          question: const ExerciseQuestion(prompt: 'q', options: ['A', 'B', 'C', 'D'], correctIndex: 0),
          sheetCode: 'H5',
          paperNumber: n,
          keyMissing: true,
        ),
    ]);
    expect(sheet.numberAt(2), 71);
    expect(sheet.indexOfNumber(70), isNull);
    expect(sheet.missingAnswerNumbers, [68, 69, 71]);
    final plan =
        SheetAnswerKeyPlan.of(sheet, choices: {69: 1, 70: 2, 71: 3}, written: const {});
    expect(plan.indexes, {'q69': 1, 'q71': 3});
    // Kept through the copy that adds the proofreading record.
    expect(sheet.items[2].copyWith(usageCount: 1).paperNumber, 71);
    expect(sheet.items[2].copyWith(usageCount: 1).keyMissing, isTrue);
  });
}
