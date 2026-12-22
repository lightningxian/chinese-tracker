import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/load_errors.dart';
import '../../services/quiz_service.dart';
import 'quiz_voice.dart';

enum QuizPhase { loading, words, playing, checking, result, failed }

/// One Quiz level: load it, read its new words (2026-12-22), answer one after another (a tap
/// moves on), send once, show the result. A new try builds new questions.
/// Level 0 practises the student's missed words (2026-12-17).
class QuizPlayViewModel extends ChangeNotifier {
  QuizPlayViewModel({
    required this.hsk,
    required int levelNo,
    required QuizSource source,
    QuizVoice? voice,
    @visibleForTesting Duration? advanceDelay,
  })  : _levelNo = levelNo,
        _source = source,
        _voice = voice,
        _advanceDelay = advanceDelay ?? const Duration(milliseconds: 350);

  final int hsk;
  int _levelNo;
  final QuizSource _source;
  final QuizVoice? _voice;
  final Duration _advanceDelay;

  /// The device can say Mandarin words (speaker buttons, listening questions).
  bool canSpeak = false;
  bool _disposed = false;
  Timer? _advance;

  QuizPhase phase = QuizPhase.loading;
  QuizLevel? level;
  QuizResult? result;
  int index = 0;

  /// The new word on the card, before the questions ([QuizPhase.words]).
  int wordIndex = 0;

  /// The choice tapped last (shown for a moment before moving on).
  int? picked;
  final Map<String, int> answers = {};

  /// Why the level could not open or be sent (shown with Try again).
  String? error;

  /// The server refused: this level is not open for the student.
  bool notOpen = false;

  /// Practise-mistakes level with no missed words left.
  bool noMistakes = false;

  int get levelNo => _levelNo;
  bool get mistakes => _levelNo == quizMistakesLevel;
  QuizQuestion? get question {
    final qs = level?.questions ?? const [];
    return index < qs.length ? qs[index] : null;
  }

  int get count => level?.questions.length ?? 0;

  List<QuizCardWord> get newWords => level?.newWords ?? const [];
  bool get onLastWord => wordIndex + 1 >= newWords.length;

  /// A level already passed: straight to the questions.
  bool get canSkipWords => level?.passedBefore == true && !onLastWord;

  void nextWord() {
    if (phase != QuizPhase.words || onLastWord) return;
    wordIndex++;
    _changed();
  }

  void previousWord() {
    if (phase != QuizPhase.words || wordIndex == 0) return;
    wordIndex--;
    _changed();
  }

  void startQuestions() {
    if (phase != QuizPhase.words) return;
    phase = QuizPhase.playing;
    _changed();
    _sayIfListening();
  }

  /// There is a next level to play after a pass.
  bool get hasNext {
    final r = result;
    return r != null && r.passed && !mistakes && _levelNo < r.lastLevel;
  }

  /// Says [text] with the device voice (a speaker button).
  void speak(String text) {
    final voice = _voice;
    if (canSpeak && voice != null && text.isNotEmpty) unawaited(voice.say(text));
  }

  /// A listening question says its word as soon as it shows.
  void _sayIfListening() {
    final q = question;
    if (phase == QuizPhase.playing && q != null && q.isListen) speak(q.say);
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _advance?.cancel();
    phase = QuizPhase.loading;
    error = null;
    notOpen = false;
    noMistakes = false;
    result = null;
    level = null;
    answers.clear();
    index = 0;
    wordIndex = 0;
    picked = null;
    _changed();
    try {
      canSpeak = await (_voice?.ready() ?? Future.value(false));
      final l = await _source.start(hsk, _levelNo, listen: canSpeak);
      if (_disposed) return;
      level = l;
      phase = newWords.isEmpty ? QuizPhase.playing : QuizPhase.words;
      _sayIfListening();
    } on FirebaseFunctionsException catch (e) {
      notOpen = e.code == 'failed-precondition';
      final details = e.details;
      noMistakes = details is Map && details['reason'] == 'no-mistakes';
      error = friendlyError(e);
      phase = QuizPhase.failed;
    } catch (e) {
      error = friendlyError(e);
      phase = QuizPhase.failed;
    }
    _changed();
  }

  /// A tap on a choice: marks it, then moves to the next question (or sends
  /// after the last one).
  void choose(int option) {
    final q = question;
    if (phase != QuizPhase.playing || q == null || picked != null) return;
    picked = option;
    answers[q.id] = option;
    _changed();
    _advance = Timer(_advanceDelay, _next);
  }

  void _next() {
    if (_disposed) return;
    picked = null;
    if (index + 1 < count) {
      index++;
      _changed();
      _sayIfListening();
    } else {
      unawaited(send());
    }
  }

  Future<void> send() async {
    if (phase == QuizPhase.checking || level == null) return;
    phase = QuizPhase.checking;
    error = null;
    _changed();
    try {
      result = await _source.finish(hsk, _levelNo, Map.of(answers));
      if (_disposed) return;
      phase = QuizPhase.result;
    } catch (e) {
      // The answers stay; "Send again" tries once more.
      error = friendlyError(e);
      phase = QuizPhase.failed;
    }
    _changed();
  }

  /// After a failed send: try sending the same answers again.
  bool get canResend => level != null && answers.length == count && result == null;

  Future<void> nextLevel() async {
    if (!hasNext) return;
    _levelNo++;
    await load();
  }

  Future<void> retry() => load();

  @override
  void dispose() {
    _disposed = true;
    _advance?.cancel();
    final voice = _voice;
    if (voice != null) unawaited(voice.stop());
    super.dispose();
  }
}
