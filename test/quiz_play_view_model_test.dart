// Quiz (owner 2026-12-16): one level, a tap moves on, one send, next level.
import 'package:chinese_tracker/features/quiz/quiz_play_view_model.dart';
import 'package:chinese_tracker/features/quiz/quiz_progress_section.dart';
import 'package:chinese_tracker/features/quiz/quiz_voice.dart';
import 'package:chinese_tracker/services/quiz_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

class _Voice implements QuizVoice {
  _Voice(this.has);
  final bool has;
  final said = <String>[];
  @override
  Future<bool> ready() async => has;
  @override
  Future<void> say(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

class _Source implements QuizSource {
  final starts = <int>[];
  final listens = <bool>[];
  List<QuizQuestion>? questions;
  List<QuizCardWord> newWords = const [];
  bool passedBefore = false;
  final sent = <Map<String, int>>[];
  Object? startError;
  Object? finishError;
  bool pass = true;

  @override
  Future<QuizOverview> overview() async => const QuizOverview(ownHsk: 1, paths: []);

  @override
  Future<QuizLevel> start(int hsk, int levelNo, {bool listen = false}) async {
    starts.add(levelNo);
    listens.add(listen);
    if (startError != null) throw startError!;
    return QuizLevel(
      hsk: hsk,
      levelNo: levelNo,
      exam: levelNo % 10 == 0,
      mistakes: levelNo == 0,
      total: 34,
      pass: 7,
      newWords: newWords,
      passedBefore: passedBefore,
      questions: questions ?? [
        for (var i = 1; i <= 10; i++)
          QuizQuestion(id: 'q$i', type: 'meaning', prompt: '字$i', options: const ['a', 'b', 'c', 'd']),
      ],
    );
  }

  @override
  Future<List<QuizLevelWords>> words(int hsk) async => const [];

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
  QuizPlayViewModel make(_Source s, {int level = 1, QuizVoice? voice}) => QuizPlayViewModel(
        hsk: 1,
        levelNo: level,
        source: s,
        voice: voice,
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

  test('listening: asked for only with a voice; the word is said when it shows', () async {
    final s = _Source()
      ..questions = const [
        QuizQuestion(id: 'q1', type: 'meaning', prompt: '你', options: ['you', 'b', 'c', 'd']),
        QuizQuestion(id: 'q2', type: 'listen', prompt: '', options: ['好', '人', '大', '小'], say: '好'),
      ];
    final quiet = make(s);
    await quiet.load();
    expect(s.listens.last, isFalse);
    expect(quiet.canSpeak, isFalse);

    final voice = _Voice(true);
    final vm = make(s, voice: voice);
    await vm.load();
    expect(s.listens.last, isTrue);
    expect(voice.said, isEmpty, reason: 'a meaning question is not said by itself');
    vm.speak(vm.question!.sayBeforeAnswer);
    expect(voice.said, ['你']);
    vm.choose(0);
    await pumpEventQueue();
    expect(vm.question!.isListen, isTrue);
    expect(voice.said, ['你', '好'], reason: 'a listening question says its word at once');
  });

  test('the new words come first; a listening question waits for them', () async {
    final s = _Source()
      ..newWords = const [
        QuizCardWord(hanzi: '你', pinyin: 'nǐ', meaning: 'you / Kamu'),
        QuizCardWord(hanzi: '好', pinyin: 'hǎo', meaning: 'good / Baik'),
      ]
      ..questions = const [
        QuizQuestion(id: 'q1', type: 'listen', prompt: '', options: ['好', '人', '大', '小'], say: '好'),
      ];
    final voice = _Voice(true);
    final vm = make(s, voice: voice);
    await vm.load();
    expect(vm.phase, QuizPhase.words);
    vm.choose(0);
    expect(vm.answers, isEmpty, reason: 'no question is open yet');
    vm.previousWord();
    expect(vm.wordIndex, 0);
    expect(vm.canSkipWords, isFalse, reason: 'a new level: read them');
    vm.nextWord();
    expect(vm.onLastWord, isTrue);
    vm.nextWord();
    expect(vm.wordIndex, 1);
    vm.previousWord();
    expect(vm.wordIndex, 0);
    expect(voice.said, isEmpty);
    vm.startQuestions();
    expect(vm.phase, QuizPhase.playing);
    expect(voice.said, ['好']);

    s.passedBefore = true;
    await vm.retry();
    expect(vm.phase, QuizPhase.words);
    expect(vm.canSkipWords, isTrue);
    vm.nextWord();
    expect(vm.canSkipWords, isFalse, reason: 'the last card has the start button');
  });

  test('missed words by days, from the server and from an older one', () {
    final due = QuizPath.fromServer({'hsk': 1, 'missed': 5, 'missedDue': 2, 'missedNext': ''});
    expect((due.missed, due.missedDue, due.missedNext), (5, 2, null));
    final rest = QuizPath.fromServer({'hsk': 1, 'missed': 5, 'missedDue': 0, 'missedNext': '20261225'});
    expect((rest.missedDue, rest.missedNext), (0, DateTime(2026, 12, 25)));
    expect(QuizPath.fromServer({'hsk': 1, 'missed': 5}).missedDue, 5);
    expect(QuizResult.fromServer({'missed': 3, 'missedDue': 0, 'missedNext': '20261225'}).missedNext,
        DateTime(2026, 12, 25));
    final level = QuizLevel.fromServer({
      'kind': 'learn',
      'passedBefore': true,
      'newWords': [
        {'hanzi': '爱', 'pinyin': 'ài', 'meaning': 'to love / Cinta'}
      ],
    });
    expect((level.newWords.single.hanzi, level.newWords.single.meaning, level.passedBefore),
        ('爱', 'to love / Cinta', true));
    expect(QuizLevel.fromServer({'kind': 'exam'}).newWords, isEmpty);
  });

  test('what a speaker may say before the answer never gives it away', () {
    const pinyin = QuizQuestion(id: 'a', type: 'pinyin', prompt: '好', options: ['hǎo', 'b', 'c', 'd']);
    const hanzi = QuizQuestion(id: 'b', type: 'hanzi', prompt: 'good', options: ['好', '人', '大', '小']);
    const meaning = QuizQuestion(id: 'c', type: 'meaning', prompt: '好', options: ['good', 'b', 'c', 'd']);
    expect(pinyin.sayBeforeAnswer, '');
    expect(hanzi.sayBeforeAnswer, '');
    expect(meaning.sayBeforeAnswer, '好');
    expect(hanzi.wordAfterAnswer(0), '好');
    expect(pinyin.wordAfterAnswer(0), '好');
    final fromServer = QuizQuestion.fromServer({'id': 'q1', 'type': 'listen', 'prompt': '', 'options': ['好'], 'say': '5aW9'});
    expect(fromServer.say, '好');
  });

  test('practise mistakes: level 0, no next level, none left says so', () async {
    final s = _Source();
    final vm = make(s, level: quizMistakesLevel);
    await vm.load();
    expect(vm.mistakes, isTrue);
    await answerAll(vm);
    expect(vm.result!.passed, isTrue);
    expect(vm.hasNext, isFalse, reason: 'practice never opens levels');

    s.startError = FirebaseFunctionsException(
        code: 'failed-precondition', message: 'none', details: {'reason': 'no-mistakes'});
    await vm.retry();
    expect(vm.phase, QuizPhase.failed);
    expect(vm.noMistakes, isTrue);
  });

  test('Mandarin voice: mainland first, never Cantonese', () {
    expect(pickMandarin(['en-US', 'zh-HK', 'zh-TW', 'zh-CN']), 'zh-CN');
    expect(pickMandarin(['en-US', 'yue-HK', 'zh_TW']), 'zh_TW');
    expect(pickMandarin(['en-US', 'zh-HK']), isNull);
    expect(pickMandarin(const []), isNull);
  });

  test('progress for staff and parents: levels, stars, exams, missed words', () {
    final paths = QuizPathSummary.listFrom({
      'hsk1': {
        'total': 34,
        'best': {'1': 100, '2': 80, '3': 50, '10': 70},
      },
      'missed': {
        'hsk1': ['好', '人'],
        'hsk2': ['大'],
      },
    });
    expect(paths.map((p) => p.hsk), [1, 2]);
    final p = paths.first;
    expect(p.passed, 3);
    expect(p.stars, 3 + 2 + 1);
    expect(p.examsPassed, 1);
    expect(p.examsTotal, 4);
    expect(p.missed, 2);
    expect(QuizPathSummary.listFrom(null), isEmpty);
  });

  test('stars and exam levels', () {
    expect([null, 60, 70, 79, 80, 99, 100].map(quizStars), [0, 0, 1, 1, 2, 2, 3]);
    expect(quizIsExam(10, 34), isTrue);
    expect(quizIsExam(9, 34), isFalse);
    expect(quizIsExam(34, 34), isTrue);
  });
}
