// The exercise review as the functions send it, attempts and mistakes
// (contract 2026-12-22).
import 'package:chinese_tracker/features/student/exercise_result_view.dart';
import 'package:chinese_tracker/l10n/l10n.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_mistakes.dart';
import 'package:chinese_tracker/models/exercise_result.dart';
import 'package:chinese_tracker/models/exercise_review.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _payload() => {
      'resultId': 'ex1_u1_abc',
      'exerciseId': 'ex1',
      'title': 'Lesson 3',
      'category': 'exercise',
      'studentId': 'u1',
      'studentName': 'Ani',
      'score': 40,
      'correct': 1,
      'total': 4,
      'earned': 1.5,
      'possible': 13,
      'status': 'pending_marking',
      'open': 1,
      'late': false,
      'attemptNo': null,
      'durationSeconds': 95,
      'submittedAtMs': 1766380000000,
      'answersSaved': true,
      'missingQuestions': 2,
      'questions': [
        {'id': 'q1', 'type': 'multiple_choice', 'prompt': 'one', 'options': ['A1', 'B1'], 'context': 'text'},
        {'id': 'q2', 'type': 'compose_sentences', 'prompt': '', 'segments': ['我', '去'], 'contextSame': true},
        {'id': 'q3', 'type': 'essay', 'prompt': 'write'},
        {'id': 'q4', 'type': 'multiple_choice', 'prompt': 'four', 'options': ['A4', 'B4']},
        {'id': 'q5', 'type': 'multiple_choice', 'prompt': 'five', 'options': ['A5', 'B5']},
      ],
      'answers': {
        'q1': {'index': 1},
        'q2': {'order': ['去', '我']},
        'q3': {'text': '我很好'},
        'q5': {'index': 0},
        'bad': {},
      },
      'review': [
        {'questionId': 'q1', 'answered': true, 'correct': true, 'credit': 1, 'correctAnswer': {'index': 1}, 'marking': null},
        {
          'questionId': 'q2', 'answered': true, 'correct': false, 'credit': 0,
          'correctAnswer': {'order': ['我', '去'], 'also': ['去我']},
        },
        {
          'questionId': 'q3', 'answered': true, 'correct': false, 'credit': 0, 'needsMarking': true,
          'correctAnswer': {},
          'marking': {
            'status': 'marked', 'points': 7.5,
            'rubric': {'grammar': 30, 'vocabulary': 20, 'content': 25},
            'comment': 'Good', 'correction': '我很好。', 'markedByName': 'Lin',
          },
        },
        {'questionId': 'q4', 'answered': false, 'correct': false, 'noKey': true, 'correctAnswer': {}},
        {'questionId': 'q5', 'answered': true, 'correct': false, 'credit': 0, 'correctAnswer': {'index': 1}},
      ],
      'bySkill': {
        'reading': {'correct': 1, 'total': 4, 'credit': 2},
      },
      'transcripts': [
        {'questionId': 'q1', 'audioUrl': 'https://a', 'text': '你好'},
      ],
      'words': {
        'q5': [
          {'h': '去', 'p': 'qù', 'id': 'pergi', 'en': 'to go'},
        ],
      },
    };

void main() {
  test('getExerciseReview is read in full', () {
    final d = ExerciseReviewData.fromServer(_payload());
    expect(d.resultId, 'ex1_u1_abc');
    expect(d.studentName, 'Ani');
    expect(d.answersSaved, isTrue);
    expect(d.missingQuestions, 2);
    expect(d.durationSeconds, 95);
    expect(d.attemptNo, isNull);
    expect(d.submittedAt!.millisecondsSinceEpoch, 1766380000000);
    expect(d.categoryType, ExerciseCategory.exercise);
    expect(d.isExam, isFalse);
    expect(d.questions, hasLength(5));
    expect(d.questions[1].context, 'text');
    expect(d.answers.keys, ['q1', 'q2', 'q3', 'q5']);
    expect(d.answers['q2']!.order, ['去', '我']);

    final r = d.result;
    expect(r.isPending, isTrue);
    expect(r.open, 1);
    expect(r.earned, 1.5);
    expect(r.durationSeconds, 95);
    expect(r.left, isNull);
    expect(r.bySkill['reading']!.scaled, 50, reason: 'credit, not correct');
    expect(r.transcripts.single.text, '你好');
    expect(r.words['q5']!.single.indonesian, 'pergi');
    expect(r.review['q2']!.alsoOrders, ['去我']);
    expect(r.review['q4']!.noKey, isTrue);
    expect(r.review['q1']!.marking, isNull);
    final m = r.review['q3']!.marking!;
    expect(m.marked, isTrue);
    expect(m.points, 7.5);
    expect(m.rubric, {'grammar': 30, 'vocabulary': 20, 'content': 25});
    expect(m.correction, '我很好。');
    expect(r.review['q3']!.needsMarking, isFalse);
    expect(d.wrongIds, ['q2', 'q5'], reason: 'no essay, no question without a key');
  });

  test('an old payload (no new fields) still reads', () {
    final r = PlayResult.fromServer({
      'score': 50, 'correct': 1, 'status': 'final',
      'review': [
        {'questionId': 'q1', 'correct': true, 'correctAnswer': {'index': 0}},
      ],
      'bySkill': {'reading': {'correct': 1, 'total': 2}},
    }, questionCount: 2, durationSeconds: 9);
    expect(r.total, 2);
    expect(r.durationSeconds, 9);
    expect(r.resultId, '');
    expect(r.earned, isNull);
    expect(r.transcripts, isEmpty);
    expect(r.words, isEmpty);
    expect(r.review['q1']!.noKey, isFalse);
    expect(r.bySkill['reading']!.scaled, 50);
  });

  test('an attempt result reads its status and points; old ones are final', () {
    final r = ExerciseResult.fromMap('r1', {
      'studentId': 'u1', 'exerciseId': 'e1', 'score': 0, 'status': 'pending_marking',
      'points': {
        'q1': {'earned': 0.5, 'max': 1, 'skill': 'typing', 'review': true, 'reason': 'tone'},
        'q2': {'earned': 10, 'max': 10, 'marked': true},
      },
    });
    expect(r.isPending, isTrue);
    expect(r.points['q1']!.credit, 0.5);
    expect(r.points['q1']!.review, isTrue);
    expect(r.points['q1']!.reason, 'tone');
    expect(r.points['q2']!.marked, isTrue);
    expect(r.points['q2']!.isRight, isTrue);
    final old = ExerciseResult.fromMap('r0', {'score': 80});
    expect(old.isPending, isFalse);
    expect(old.points, isEmpty);
  });

  test('the mistakes list counts what is due and says when the next is', () {
    expect(ExerciseMistakes.fromMap(null).total, 0);
    final m = ExerciseMistakes.fromMap({
      'items': {
        'a': {'exerciseId': 'e', 'addedAtMs': 1, 'right': 0, 'lastRightDay': '', 'dueDay': '20261222'},
        'b': {'exerciseId': 'e', 'addedAtMs': 1, 'right': 1, 'lastRightDay': '20261222', 'dueDay': '20261225'},
      },
    });
    expect(m.total, 2);
    expect(m.dueCount('20261221'), 0);
    expect(m.nextDue('20261221'), DateTime(2026, 12, 22));
    expect(m.dueCount('20261222'), 1);
    expect(m.nextDue('20261222'), isNull);
    expect(m.dueCount('20261225'), 2);
    expect(ExerciseMistakes.dayKey(DateTime(2027, 1, 5)), '20270105');
    expect(m.lastPlayedAt, isNull);
    final played = DateTime(2026, 12, 22, 9);
    expect(ExerciseMistakes.fromMap({'lastPlayedAt': Timestamp.fromDate(played)}).lastPlayedAt, played);
  });

  test('word order keeps its other right orders and can miss its key', () {
    const q = ExerciseQuestion(
        prompt: '', segments: ['今天', '我', '去'], altOrders: ['我今天去']);
    final map = q.toMap(ExerciseType.composeSentences);
    expect(map['altOrders'], ['我今天去']);
    final back = ExerciseQuestion.fromMap(map, exerciseType: ExerciseType.composeSentences);
    expect(back.altOrders, ['我今天去']);
    expect(back.copyWith(explanation: 'why').altOrders, ['我今天去']);
    expect(back.copyWith(altOrders: const []).toMap(ExerciseType.composeSentences),
        isNot(contains('altOrders')));

    const item = QuestionBankItem(
        id: 'a', ownerId: 'o', type: ExerciseType.composeSentences, question: q);
    expect(item.needsAnswer, isFalse);
    expect(item.copyWith(keyMissing: true).needsAnswer, isTrue);
  });

  testWidgets('the result page shows the review and the wrong-only filter', (tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ExerciseResultView(
          data: ExerciseReviewData.fromServer(_payload()),
          onDone: () => done++,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('1. one'), findsOneWidget);
    expect(find.textContaining('5. five'), findsOneWidget);
    final l = AppLocalizations.of(tester.element(find.byType(ExerciseResultView)));
    expect(find.text(l.exercisePlayTryAgain), findsNothing, reason: 'no callback, no button');
    await tester.tap(find.text(l.playReviewWrongOnly(3)));
    await tester.pumpAndSettle();
    expect(find.textContaining('1. one'), findsNothing);
    await tester.tap(find.text(l.exercisePlayDone).first);
    expect(done, 1);
  });
}
