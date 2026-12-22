import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../core/session/active_firebase.dart';

/// Quiz editor (owner 2026-12-21, "make an editor for the quiz"): the admin
/// edits each HSK level's words and the Quiz rules. Everything goes through
/// the functions `quizAdmin`, `saveQuizWords` and `saveQuizRules`
/// (`functions/handlers/quiz.js`); the app never writes `quiz_words` itself.

int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

List<String> _strings(Object? v) => [
      for (final x in (v is List ? v : const []))
        if ('$x'.trim().isNotEmpty) '$x'.trim(),
    ];

/// Meanings typed in one box, separated by `;`.
List<String> splitMeanings(String text) => [
      for (final part in text.split(';'))
        if (part.trim().isNotEmpty) part.trim(),
    ];

@immutable
class QuizWord {
  const QuizWord({required this.s, required this.p, this.i = const [], this.m});

  /// Simplified Chinese.
  final String s;
  final String p;

  /// Indonesian meanings.
  final List<String> i;

  /// English meanings; null = not given (an import): the server adds the
  /// built-in English of the same word.
  final List<String>? m;

  factory QuizWord.fromServer(Map<String, dynamic> map) => QuizWord(
        s: '${map['s'] ?? ''}',
        p: '${map['p'] ?? ''}',
        i: _strings(map['i']),
        m: _strings(map['m']),
      );

  Map<String, dynamic> toServer() => {
        's': s,
        'p': p,
        'i': i,
        if (m != null) 'm': m,
      };

  String get indonesian => i.join('; ');
  String get english => (m ?? const []).join('; ');
  bool get hasEnglish => (m ?? const []).isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is QuizWord &&
      other.s == s &&
      other.p == p &&
      listEquals(other.i, i) &&
      listEquals(other.m, m);

  @override
  int get hashCode => Object.hash(s, p, Object.hashAll(i), m == null ? null : Object.hashAll(m!));
}

/// How a Quiz path is made (settings/quiz).
@immutable
class QuizRules {
  const QuizRules({
    this.perLevel = 5,
    this.questions = 10,
    this.pass = 7,
    this.examEvery = 10,
  });

  /// New words a learning level brings.
  final int perLevel;

  /// Questions in a level.
  final int questions;

  /// Right answers needed to pass.
  final int pass;

  /// An exam every N levels (the Nth level of each block).
  final int examEvery;

  static const perLevelRange = (1, 20);
  static const questionsRange = (4, 30);
  static const examEveryRange = (2, 30);

  /// The Quiz level (1-based) that brings the word at [index] of the list,
  /// as `levelInfo` in `functions/quiz.js` lays them out: every
  /// [examEvery]th level is an exam and brings no new words.
  int levelOfWord(int index) {
    final learn = index ~/ perLevel;
    final perBlock = examEvery - 1;
    return (learn ~/ perBlock) * examEvery + learn % perBlock + 1;
  }

  /// What is wrong with these rules, or null when they are fine.
  String? get problem {
    bool out(int v, (int, int) r) => v < r.$1 || v > r.$2;
    if (out(perLevel, perLevelRange)) return 'perLevel';
    if (out(questions, questionsRange)) return 'questions';
    if (pass < 1 || pass > questions) return 'pass';
    if (out(examEvery, examEveryRange)) return 'examEvery';
    return null;
  }

  factory QuizRules.fromServer(Object? raw) {
    final m = raw is Map ? raw : const {};
    return QuizRules(
      perLevel: _int(m['perLevel'], 5),
      questions: _int(m['questions'], 10),
      pass: _int(m['pass'], 7),
      examEvery: _int(m['examEvery'], 10),
    );
  }

  Map<String, dynamic> toServer() => {
        'perLevel': perLevel,
        'questions': questions,
        'pass': pass,
        'examEvery': examEvery,
      };

  @override
  bool operator ==(Object other) =>
      other is QuizRules &&
      other.perLevel == perLevel &&
      other.questions == questions &&
      other.pass == pass &&
      other.examEvery == examEvery;

  @override
  int get hashCode => Object.hash(perLevel, questions, pass, examEvery);
}

@immutable
class QuizLevelCount {
  const QuizLevelCount({required this.hsk, required this.words, required this.levels});
  final int hsk;
  final int words;
  final int levels;
}

/// One HSK level's list as the editor opens it.
@immutable
class QuizWordList {
  const QuizWordList({
    required this.hsk,
    required this.words,
    required this.version,
    required this.builtIn,
    this.builtInCount = 0,
    this.counts = const [],
    this.rules = const QuizRules(),
  });

  final int hsk;
  final List<QuizWord> words;

  /// 0 = the built-in list; the editor sends it back with a save.
  final int version;
  final bool builtIn;
  final int builtInCount;
  final List<QuizLevelCount> counts;
  final QuizRules rules;

  factory QuizWordList.fromServer(Map<String, dynamic> m) => QuizWordList(
        hsk: _int(m['hsk'], 1),
        words: [
          for (final w in (m['words'] as List? ?? const []))
            if (w is Map) QuizWord.fromServer(Map<String, dynamic>.from(w)),
        ],
        version: _int(m['version']),
        builtIn: m['builtIn'] == true,
        builtInCount: _int(m['builtInCount']),
        counts: [
          for (final c in (m['counts'] as List? ?? const []))
            if (c is Map)
              QuizLevelCount(hsk: _int(c['hsk']), words: _int(c['words']), levels: _int(c['levels'])),
        ],
        rules: QuizRules.fromServer(m['rules']),
      );
}

/// Where the editor gets and saves its data; tests pass a fake.
abstract class QuizAdminSource {
  Future<QuizWordList> load(int hsk);

  /// Saves the whole list; returns the new version.
  Future<int> saveWords(int hsk, List<QuizWord> words, {required int baseVersion});

  /// Back to the built-in list.
  Future<void> reset(int hsk, {required int baseVersion});
  Future<QuizRules> saveRules(QuizRules rules);
}

class QuizAdminService implements QuizAdminSource {
  QuizAdminService({FirebaseFunctions? functions})
      : _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    final r = await _functions.httpsCallable(name).call(data);
    return Map<String, dynamic>.from(r.data as Map);
  }

  @override
  Future<QuizWordList> load(int hsk) async =>
      QuizWordList.fromServer(await _call('quizAdmin', {'hsk': hsk}));

  @override
  Future<int> saveWords(int hsk, List<QuizWord> words, {required int baseVersion}) async {
    final r = await _call('saveQuizWords', {
      'hsk': hsk,
      'baseVersion': baseVersion,
      'words': [for (final w in words) w.toServer()],
    });
    return _int(r['version']);
  }

  @override
  Future<void> reset(int hsk, {required int baseVersion}) =>
      _call('saveQuizWords', {'hsk': hsk, 'baseVersion': baseVersion, 'reset': true});

  @override
  Future<QuizRules> saveRules(QuizRules rules) async =>
      QuizRules.fromServer((await _call('saveQuizRules', {'rules': rules.toServer()}))['rules']);
}
