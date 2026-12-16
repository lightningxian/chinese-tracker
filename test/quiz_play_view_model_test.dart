// Quiz (owner 2026-12-16): one level, a tap moves on, one send, next level.
import 'package:chinese_tracker/features/quiz/quiz_play_view_model.dart';
import 'package:chinese_tracker/services/quiz_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

class _Source implements QuizSource {
  final starts = <int>[];
  final sent = <Map<String, int>>[];
  Object? startError;
  Object? finishError;
  bool pass = true;

  @override
  Future<QuizOverview> overview() async => const QuizOverview(ownHsk: 1, paths: []);

  @override
  Future<QuizLevel> start(int hsk, int levelNo) async {
    starts.add(levelNo);
    if (startError != null) throw startError!;
    return QuizLevel(
      hsk: hsk,
      levelNo: levelNo,
      exam: levelNo % 10 == 0,
      total: 34,
      pass: 7,
      questions: [
        for (var i = 1; i <= 10; i++)
          QuizQuestion(id: 'q$i', type: 'meaning', prompt: '字$i', options: const ['a', 'b', 'c', 'd']),
      ],
    );
  }

  @override
  Future<QuizResult> finish(int hsk, int levelNo, Map<String, int> answers) async {
    sent.add(answers);
    if (finishError != null) throw finishError!;
    return QuizResult(
      correct: pass ? 8 : 5,
      total: 10,
      score: pass ? 80 : 50,
      passed: pass,
      pass: 7,
      unlocked: pass ? levelNo + 1 : levelNo,
      lastLevel: 34,
    );
  }
}

void main() {
  QuizPlayViewModel make(_Source s, {int level = 1}) => QuizPlayViewModel(
        hsk: 1,
        levelNo: level,
        source: s,
        advanceDelay: Duration.zero,
      );

  Future<void> answerAll(QuizPlayViewModel vm) async {
    for (var i = 0; i < 10; i++) {
      vm.choose(i % 4);
      await pumpEventQueue();
    }
  }

  test('a tap moves on; after the 10th the level is sent once', () async {
    final s = _Source();
    final vm = make(s);
    await vm.load();
    expect(vm.phase, QuizPhase.playing);
    vm.choose(2);
    vm.choose(3); // a second tap before moving on is ignored
    await pumpEventQueue();
    expect(vm.index, 1);
    expect(vm.answers['q1'], 2);
    for (var i = 1; i < 10; i++) {
      vm.choose(0);
      await pumpEventQueue();
    }
    expect(vm.phase, QuizPhase.result);
    expect(s.sent, hasLength(1));
    expect(s.sent.single, hasLength(10));
    expect(vm.result!.passed, isTrue);
    expect(vm.hasNext, isTrue);
  });

  test('next level after a pass; a fail offers only try again', () async {
    final s = _Source();
    final vm = make(s, level: 3);
    await vm.load();
    await answerAll(vm);
    await vm.nextLevel();
    expect(vm.levelNo, 4);
    expect(s.starts, [3, 4]);
    expect(vm.answers, isEmpty);

    s.pass = false;
    await answerAll(vm);
    expect(vm.hasNext, isFalse);
    await vm.retry();
    expect(s.starts, [3, 4, 4], reason: 'try again builds the level anew');
  });

  test('the last level has no next one', () async {
    final s = _Source();
    final vm = make(s, level: 34);
    await vm.load();
    await answerAll(vm);
    expect(vm.result!.passed, isTrue);
    expect(vm.hasNext, isFalse);
  });

  test('a closed level says so; a failed send keeps the answers to send again', () async {
    final s = _Source()
      ..startError = FirebaseFunctionsException(code: 'failed-precondition', message: 'not open');
    final vm = make(s, level: 5);
    await vm.load();
    expect(vm.phase, QuizPhase.failed);
    expect(vm.notOpen, isTrue);

    s
      ..startError = null
      ..finishError = Exception('offline');
    await vm.retry();
    await answerAll(vm);
    expect(vm.phase, QuizPhase.failed);
    expect(vm.canResend, isTrue);
    s.finishError = null;
    await vm.send();
    expect(vm.phase, QuizPhase.result);
    expect(s.sent.last, hasLength(10));
  });

  test('stars and exam levels', () {
    expect([null, 60, 70, 79, 80, 99, 100].map(quizStars), [0, 0, 1, 1, 2, 2, 3]);
    expect(quizIsExam(10, 34), isTrue);
    expect(quizIsExam(9, 34), isFalse);
    expect(quizIsExam(34, 34), isTrue);
  });
}
