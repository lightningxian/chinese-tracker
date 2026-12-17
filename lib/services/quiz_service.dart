import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Quiz (owner 2026-12-16): a game-like path per HSK level, made from the
/// HSK word list on the server (`functions/handlers/quiz.js`). The answers
/// never come to the device before the level is sent.

/// Passed levels: a best score of 70 or more.
const quizPassScore = 70;

/// Every 10th level is an exam, and so is the last level of a path.
bool quizIsExam(int levelNo, int total) => levelNo % 10 == 0 || levelNo == total;

/// Stars for a best score: 70–79 one, 80–99 two, 100 three.
int quizStars(int? score) {
  if (score == null || score < quizPassScore) return 0;
  if (score >= 100) return 3;
  return score >= 80 ? 2 : 1;
}

int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

@immutable
class QuizPath {
  const QuizPath({
    required this.hsk,
    required this.open,
    required this.total,
    required this.words,
    required this.unlocked,
    this.best = const {},
    this.missed = 0,
  });

  final int hsk;
  final bool open;
  final int total;
  final int words;

  /// The highest level the student may play.
  final int unlocked;

  /// Best score (0–100) per level number.
  final Map<int, int> best;

  /// Words answered wrong and not yet answered right again (2026-12-17).
  final int missed;

  int get passed => best.values.where((s) => s >= quizPassScore).length;

  factory QuizPath.fromServer(Map<String, dynamic> m) {
    final best = <int, int>{};
    final raw = m['best'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final n = int.tryParse('${e.key}');
        if (n != null) best[n] = _int(e.value);
      }
    }
    return QuizPath(
      hsk: _int(m['hsk'], 1),
      open: m['open'] == true,
      total: _int(m['total']),
      words: _int(m['words']),
      unlocked: _int(m['unlocked'], 1),
      best: best,
      missed: _int(m['missed']),
    );
  }
}

@immutable
class QuizOverview {
  const QuizOverview({required this.ownHsk, required this.paths});

  final int ownHsk;
  final List<QuizPath> paths;

  QuizPath? path(int hsk) {
    for (final p in paths) {
      if (p.hsk == hsk) return p;
    }
    return null;
  }

  factory QuizOverview.fromServer(Map<String, dynamic> m) => QuizOverview(
        ownHsk: _int(m['ownHsk'], 1),
        paths: [
          for (final p in (m['paths'] as List? ?? const []))
            QuizPath.fromServer(Map<String, dynamic>.from(p as Map)),
        ],
      );
}

/// What a question shows: `meaning` (word → meaning), `hanzi` (meaning →
/// word), `pinyin` (word → pinyin), `reading` (pinyin → word), `listen`
/// (the device says the word → word; 2026-12-17).
@immutable
class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.type,
    required this.prompt,
    required this.options,
    this.say = '',
  });

  final String id;
  final String type;
  final String prompt;
  final List<String> options;

  /// The word the device says (listening questions only).
  final String say;

  bool get isListen => type == 'listen';

  /// The prompt is Chinese characters (shown big).
  bool get promptIsHanzi => type == 'meaning' || type == 'pinyin';

  /// The choices are Chinese characters.
  bool get optionsAreHanzi => type == 'hanzi' || type == 'reading' || type == 'listen';

  /// The word a speaker button may say while the question is open without
  /// giving the answer away: only when the prompt is the word itself and
  /// the choices are meanings.
  String get sayBeforeAnswer => isListen ? say : (type == 'meaning' ? prompt : '');

  /// The Chinese word of the question, once answered (for the review).
  String wordAfterAnswer(int answer) {
    if (promptIsHanzi) return prompt;
    return answer >= 0 && answer < options.length ? options[answer] : '';
  }

  factory QuizQuestion.fromServer(Map<String, dynamic> m) {
    var say = '';
    final raw = m['say'];
    if (raw is String && raw.isNotEmpty) {
      try {
        say = utf8.decode(base64.decode(raw));
      } catch (_) {}
    }
    return QuizQuestion(
      id: '${m['id']}',
      type: '${m['type'] ?? 'meaning'}',
      prompt: '${m['prompt'] ?? ''}',
      options: [for (final o in (m['options'] as List? ?? const [])) '$o'],
      say: say,
    );
  }
}

@immutable
class QuizLevel {
  const QuizLevel({
    required this.hsk,
    required this.levelNo,
    required this.exam,
    required this.total,
    required this.pass,
    required this.questions,
    this.mistakes = false,
  });

  final int hsk;
  final int levelNo;
  final bool exam;

  /// A level made from the student's missed words (level number 0).
  final bool mistakes;

  /// Levels on this path.
  final int total;

  /// Right answers needed to pass.
  final int pass;
  final List<QuizQuestion> questions;

  factory QuizLevel.fromServer(Map<String, dynamic> m) => QuizLevel(
        hsk: _int(m['hsk'], 1),
        levelNo: _int(m['levelNo'], 1),
        exam: m['kind'] == 'exam',
        mistakes: m['kind'] == 'mistakes',
        total: _int(m['total']),
        pass: _int(m['pass'], 7),
        questions: [
          for (final q in (m['questions'] as List? ?? const []))
            QuizQuestion.fromServer(Map<String, dynamic>.from(q as Map)),
        ],
      );
}

@immutable
class QuizReviewLine {
  const QuizReviewLine({
    required this.id,
    required this.given,
    required this.answer,
    required this.correct,
  });

  final String id;
  final int? given;
  final int answer;
  final bool correct;
}

@immutable
class QuizResult {
  const QuizResult({
    required this.correct,
    required this.total,
    required this.score,
    required this.passed,
    required this.pass,
    required this.unlocked,
    required this.lastLevel,
    this.review = const [],
    this.missed = 0,
  });

  final int correct;
  final int total;
  final int score;
  final bool passed;
  final int pass;
  final int unlocked;
  final int lastLevel;
  final List<QuizReviewLine> review;

  /// Words left on the student's missed list for this HSK level.
  final int missed;

  factory QuizResult.fromServer(Map<String, dynamic> m) => QuizResult(
        correct: _int(m['correct']),
        total: _int(m['total'], 10),
        score: _int(m['score']),
        passed: m['passed'] == true,
        pass: _int(m['pass'], 7),
        unlocked: _int(m['unlocked'], 1),
        lastLevel: _int(m['lastLevel']),
        missed: _int(m['missed']),
        review: [
          for (final r in (m['review'] as List? ?? const []))
            if (r is Map)
              QuizReviewLine(
                id: '${r['id']}',
                given: r['given'] is num ? (r['given'] as num).toInt() : null,
                answer: _int(r['answer']),
                correct: r['correct'] == true,
              ),
        ],
      );
}

/// Level number 0 = practise the missed words of that HSK level.
const quizMistakesLevel = 0;

/// Where the Quiz screens get their data; tests pass a fake.
abstract class QuizSource {
  Future<QuizOverview> overview();

  /// [listen]: the device can speak Mandarin, so listening questions may come.
  Future<QuizLevel> start(int hsk, int levelNo, {bool listen = false});
  Future<QuizResult> finish(int hsk, int levelNo, Map<String, int> answers);
}

class QuizService implements QuizSource {
  QuizService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(String name, [Map<String, dynamic>? data]) async {
    final r = await _functions.httpsCallable(name).call(data ?? const {});
    return Map<String, dynamic>.from(r.data as Map);
  }

  @override
  Future<QuizOverview> overview() async => QuizOverview.fromServer(await _call('quizOverview'));

  Map<String, dynamic> _level(int hsk, int levelNo) => {
        'hsk': hsk,
        if (levelNo == quizMistakesLevel) 'mistakes': true else 'levelNo': levelNo,
      };

  @override
  Future<QuizLevel> start(int hsk, int levelNo, {bool listen = false}) async =>
      QuizLevel.fromServer(await _call('startQuizLevel', {..._level(hsk, levelNo), 'listen': listen}));

  @override
  Future<QuizResult> finish(int hsk, int levelNo, Map<String, int> answers) async =>
      QuizResult.fromServer(await _call('finishQuizLevel', {..._level(hsk, levelNo), 'answers': answers}));
}
