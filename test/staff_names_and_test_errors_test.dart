import 'package:chinese_tracker/features/tests/test_labels.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_id.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/marking_item.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 2026-12-26: the marking queue names students as staff see them
// everywhere, and a code whose worksheet lacks answers says so.
MarkingItem _item({String chinese = ''}) => MarkingItem(
      id: 'm',
      source: 'test',
      resultId: 'r',
      title: 'H2',
      studentId: 's',
      studentName: 'Rina',
      studentNameChinese: chinese,
      questionId: 'q',
      type: ExerciseType.essay,
      prompt: '',
      answerText: '',
      characterCount: 0,
      accepted: const [],
      keywords: const [],
      reason: MarkingReason.freeWriting,
      machinePoints: 0,
      maxPoints: 10,
      status: 'open',
    );

class _Refused extends FirebaseFunctionsException {
  _Refused(Map<String, Object> details)
      : super(message: 'x', code: 'failed-precondition', details: details);
}

void main() {
  test('the marking queue shows the Chinese name first', () {
    expect(_item(chinese: '丽娜').staffLabel, '丽娜 (Rina)');
    expect(_item().staffLabel, 'Rina', reason: 'an answer from before has no Chinese name');
  });

  test('a paper without all its answers is refused in plain words', () {
    final e = _Refused({'reason': 'no-answers', 'missing': 3});
    expect(testErrorMessage(AppLocalizationsEn(), e), contains('3 questions have no answer'));
    expect(testErrorMessage(AppLocalizationsId(), e), contains('3 soal belum punya jawaban'));
  });
}
