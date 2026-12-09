import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/load_errors.dart';
import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../services/exercise_play_service.dart';
import '../../services/firestore_service.dart';

/// Where [ExercisePlayViewModel] gets its data. The app uses
/// [FirebaseExercisePlaySource]; tests pass a fake.
abstract class ExercisePlaySource {
  Future<bool> canAccess(String exerciseId);
  Future<Exercise?> getExercise(String exerciseId);
  Future<ExercisePeek> peek(Exercise exercise);
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false});
}

class FirebaseExercisePlaySource implements ExercisePlaySource {
  FirebaseExercisePlaySource({
    required this.firestore,
    required this.student,
    ExercisePlayService? play,
  }) : _play = play ?? ExercisePlayService();

  final FirestoreService firestore;
  final AppUser student;
  final ExercisePlayService _play;

  @override
  Future<bool> canAccess(String exerciseId) =>
      firestore.canStudentAccessExercise(exerciseId: exerciseId, student: student);

  @override
  Future<Exercise?> getExercise(String exerciseId) => firestore.getExercise(exerciseId);

  @override
  Future<ExercisePeek> peek(Exercise exercise) => _play.peek(exercise);

  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) =>
      _play.start(exercise, newAttempt: newAttempt);
}

/// Review 2026-12-09: the state and rules of playing one exercise, moved out
/// of `ExerciseScreen` (which keeps the layout, dialogs and audio players).
///
/// The student answers every question first, moving back and forth freely,
/// and submits once; the session scores the attempt on the server. A clock
/// runs from the moment the questions appear; with a time limit (the
/// package's, or the server clock of a one-attempt exam) it submits by
/// itself at zero. A one-attempt exam waits on a start screen ([peek]) so
/// the clock does not run while the student reads it.
class ExercisePlayViewModel extends ChangeNotifier {
  ExercisePlayViewModel({
    required this.exerciseId,
    required ExercisePlaySource source,
    Duration Function()? elapsed,
    bool startTicker = true,
  })  : _source = source,
        _elapsedOverride = elapsed,
        _startTicker = startTicker;

  final String exerciseId;
  final ExercisePlaySource _source;
  final Duration Function()? _elapsedOverride;
  final bool _startTicker;
  final _clock = Stopwatch();
  Timer? _ticker;
  bool _disposed = false;

  ExercisePlaySession? session;
  bool loading = true;
  bool notAssigned = false;
  bool legacy = false;

  /// A one-attempt exam that is over (opened again, or submitted twice).
  bool attemptUsed = false;

  /// HSK simulations are taken in Tests with a token (2026-11-16).
  bool hskSimulationInTests = false;
  String? loadError;

  /// A one-attempt exam not started yet: the start screen is showing.
  ExercisePeek? peek;
  Exercise? pendingExercise;

  int currentIndex = 0;

  /// Owner 2026-12-04: questions marked "Check again" (by id).
  final Set<String> flagged = {};

  int elapsedSeconds = 0;
  bool timeUp = false;
  bool finished = false;
  bool submitting = false;
  String? submitError;
  PlayResult? result;

  Exercise? get exercise => session?.exercise;
  List<PlayQuestion> get questions => session?.questions ?? const [];
  PlayQuestion get question => questions[currentIndex];
  bool get isLast => currentIndex + 1 >= questions.length;

  int? get limitSeconds {
    // One-attempt exams: the server clock (survives a reload).
    final remaining = session?.remainingSeconds;
    if (remaining != null) return remaining;
    final minutes = exercise?.timeLimitMinutes;
    return minutes == null || minutes <= 0 ? null : minutes * 60;
  }

  int get answeredCount {
    final answers = session?.answers ?? const {};
    return questions.where((q) => answers.containsKey(q.id)).length;
  }

  int get unansweredCount => questions.length - answeredCount;

  /// Question numbers (1-based) marked "Check again".
  List<int> get flaggedNumbers => [
        for (final (i, q) in questions.indexed)
          if (flagged.contains(q.id)) i + 1,
      ];

  /// Submitting now should ask first (something missing or flagged).
  bool get submitNeedsConfirm => unansweredCount > 0 || flaggedNumbers.isNotEmpty;

  /// Answers live only on this page until they are sent: leaving asks first.
  bool get inProgress =>
      session != null && questions.isNotEmpty && !finished && answeredCount > 0;

  Duration get _elapsed => _elapsedOverride?.call() ?? _clock.elapsed;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    try {
      if (!await _source.canAccess(exerciseId)) {
        notAssigned = true;
        loading = false;
        return _changed();
      }
      final ex = await _source.getExercise(exerciseId);
      if (ex == null) {
        session = null;
        loading = false;
        return _changed();
      }
      if (ex.isPackage) {
        final p = await _source.peek(ex);
        if (p.oneAttempt && (!p.started || p.finished)) {
          // Build 9D: a finished exam shows the same screen with "Start
          // attempt n" and the earlier attempts.
          peek = p;
          pendingExercise = ex;
          loading = false;
          return _changed();
        }
      }
      await _open(ex);
    } on LegacyExerciseException {
      loading = false;
      legacy = true;
      _changed();
    } on FirebaseFunctionsException catch (e) {
      _loadFailure(e);
    } catch (e) {
      loading = false;
      loadError = friendlyError(e);
      _changed();
    }
  }

  /// Start button of the exam start screen.
  Future<void> startExam() async {
    final ex = pendingExercise;
    if (ex == null || loading) return;
    final newAttempt = peek?.finished == true;
    loading = true;
    _changed();
    try {
      await _open(ex, newAttempt: newAttempt);
    } on FirebaseFunctionsException catch (e) {
      _loadFailure(e);
    } catch (e) {
      loading = false;
      loadError = friendlyError(e);
      _changed();
    }
  }

  Future<void> _open(Exercise ex, {bool newAttempt = false}) async {
    final s = await _source.start(ex, newAttempt: newAttempt);
    if (_disposed) return;
    session = s;
    peek = null;
    loading = false;
    currentIndex = 0;
    if (s.questions.isNotEmpty) _startClock();
    _changed();
  }

  void _loadFailure(FirebaseFunctionsException e) {
    final details = e.details;
    final reason = details is Map ? details['reason'] : null;
    loading = false;
    attemptUsed = reason == 'already-attempted';
    hskSimulationInTests = reason == 'hsk-simulation-in-tests';
    notAssigned = e.code == 'permission-denied';
    loadError = attemptUsed || hskSimulationInTests ? null : e.message;
    _changed();
  }

  void _startClock() {
    _clock
      ..reset()
      ..start();
    _ticker?.cancel();
    if (_startTicker) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  /// Once a second: updates the clock and submits when the time is up.
  void tick() {
    if (_disposed || finished) return;
    final elapsed = _elapsed.inSeconds;
    if (elapsed != elapsedSeconds) {
      elapsedSeconds = elapsed;
      _changed();
    }
    final limit = limitSeconds;
    if (limit != null && elapsed >= limit) submit(timeUp: true);
  }

  /// Every change in the answer area is stored at once.
  void answer(PlayAnswer? answer) {
    if (questions.isEmpty || finished) return;
    session!.answer(question, answer);
    _changed();
  }

  void goTo(int index) {
    if (index < 0 || index >= questions.length) return;
    currentIndex = index;
    _changed();
  }

  void back() => goTo(currentIndex - 1);

  void toggleFlag(String questionId) {
    if (!flagged.remove(questionId)) flagged.add(questionId);
    _changed();
  }

  Future<void> submit({bool timeUp = false}) async {
    if (submitting || result != null || session == null) return;
    _ticker?.cancel();
    _clock.stop();
    finished = true;
    submitting = true;
    submitError = null;
    this.timeUp = this.timeUp || timeUp;
    elapsedSeconds = _elapsed.inSeconds;
    _changed();
    try {
      // Grading notifications are created server-side by the
      // onExerciseResultCreated function; students cannot write them.
      result = await session!.finish(durationSeconds: _elapsed.inSeconds);
    } on FirebaseFunctionsException catch (e) {
      submitError = e.message;
    } catch (e) {
      submitError = friendlyError(e);
    } finally {
      submitting = false;
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
