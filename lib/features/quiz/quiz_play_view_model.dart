import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/load_errors.dart';
import '../../services/quiz_service.dart';

enum QuizPhase { loading, playing, checking, result, failed }

/// One Quiz level: load the questions, answer one after another (a tap
/// moves on), send once, show the result. A new try builds new questions.
class QuizPlayViewModel extends ChangeNotifier {
  QuizPlayViewModel({
    required this.hsk,
    required int levelNo,
    required QuizSource source,
    @visibleForTesting Duration? advanceDelay,
  })  : _levelNo = levelNo,
        _source = source,
        _advanceDelay = advanceDelay ?? const Duration(milliseconds: 350);

  final int hsk;
  int _levelNo;
  final QuizSource _source;
  final Duration _advanceDelay;
  bool _disposed = false;
  Timer? _advance;

  QuizPhase phase = QuizPhase.loading;
  QuizLevel? level;
  QuizResult? result;
  int index = 0;

  /// The choice tapped last (shown for a moment before moving on).
  int? picked;
  final Map<String, int> answers = {};

  /// Why the level could not open or be sent (shown with Try again).
  String? error;

  /// The server refused: this level is not open for the student.
  bool notOpen = false;

  int get levelNo => _levelNo;
  QuizQuestion? get question {
    final qs = level?.questions ?? const [];
    return index < qs.length ? qs[index] : null;
  }

  int get count => level?.questions.length ?? 0;

  /// There is a next level to play after a pass.
  bool get hasNext {
    final r = result;
    return r != null && r.passed && _levelNo < r.lastLevel;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _advance?.cancel();
    phase = QuizPhase.loading;
    error = null;
    notOpen = false;
    result = null;
    level = null;
    answers.clear();
    index = 0;
    picked = null;
    _changed();
    try {
      final l = await _source.start(hsk, _levelNo);
      if (_disposed) return;
      level = l;
      phase = QuizPhase.playing;
    } on FirebaseFunctionsException catch (e) {
      notOpen = e.code == 'failed-precondition';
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
    super.dispose();
  }
}
