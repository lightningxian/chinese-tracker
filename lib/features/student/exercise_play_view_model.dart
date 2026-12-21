import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/load_errors.dart';
import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../models/exercise_category.dart';
import '../../services/exercise_play_service.dart';
import '../../services/firestore_service.dart';
import '../../services/test_service.dart' show playAnswerFromJson;
import 'widgets/story_pages.dart';

/// Where [ExercisePlayViewModel] gets its data. The app uses
/// [FirebaseExercisePlaySource]; tests pass a fake.
/// Which screen the player shows.
enum PlayView {
  loading,
  notAssigned,
  legacy,
  attemptUsed,

  /// The start screen of a one-attempt exam.
  intro,
  loadFailed,
  notFound,
  noQuestions,
  result,
  question,
}

/// HSK simulation marks per part: listening, reading, writing out of 100
/// each, pass at 60% of the total.
@immutable
class HskMarks {
  const HskMarks(this.parts);

  /// (skill key, score) in HSK order: listening, reading, typing.
  final List<(String, SkillScore)> parts;

  int get total => parts.fold<int>(0, (n, p) => n + p.$2.scaled);
  int get maxTotal => parts.length * 100;
  int get pass => (maxTotal * 0.6).round();
  bool get passed => total >= pass;

  /// Null unless an HSK simulation result has marks per part.
  static HskMarks? of(ExerciseCategory? category, PlayResult result) {
    if (category != ExerciseCategory.hskSimulation) return null;
    final parts = <(String, SkillScore)>[
      for (final key in const ['listening', 'reading', 'typing'])
        if (result.bySkill[key] case final s?) (key, s),
    ];
    return parts.isEmpty ? null : HskMarks(parts);
  }
}

/// Which recordings to load when the question changes. The part recording
/// is left alone while its URL stays the same, so it keeps playing across
/// the questions of that part.
class PlayAudioTracker {
  String _section = '';
  String _question = '';

  /// The URLs to load now (null = leave that player alone; '' = stop it).
  ({String? section, String? question}) next(PlayQuestion q) {
    String? section;
    String? question;
    if (q.sectionAudioUrl != _section) section = _section = q.sectionAudioUrl;
    if (q.audioUrl != _question) question = _question = q.audioUrl;
    return (section: section, question: question);
  }
}

/// What a student has done in an exercise that is not sent yet: kept on
/// the device so a reload, a closed tab or a phone that drops the page does
/// not lose the answers (owner 2026-12-16).
@immutable
class ExerciseDraft {
  const ExerciseDraft({
    required this.startedAtMs,
    required this.questionIds,
    this.answers = const {},
    this.flagged = const {},
    this.index = 0,
  });

  /// When the questions first appeared (the clock runs from here).
  final int startedAtMs;

  /// The questions it belongs to; a changed package drops the draft.
  final List<String> questionIds;
  final Map<String, PlayAnswer> answers;
  final Set<String> flagged;
  final int index;

  /// A practice draft is kept for a day.
  static const maxAge = Duration(hours: 24);

  bool fits(List<PlayQuestion> questions) =>
      listEquals(questionIds, [for (final q in questions) q.id]);

  Map<String, dynamic> toJson() => {
        'startedAtMs': startedAtMs,
        'questionIds': questionIds,
        'answers': answers.map((k, v) => MapEntry(k, v.toJson())),
        'flagged': flagged.toList(),
        'index': index,
      };

  static ExerciseDraft? fromJson(Map<String, dynamic> m) {
    final started = (m['startedAtMs'] as num?)?.toInt();
    final ids = m['questionIds'];
    if (started == null || ids is! List) return null;
    final answers = <String, PlayAnswer>{};
    final raw = m['answers'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is! Map) continue;
        final a = playAnswerFromJson(Map<String, dynamic>.from(v));
        if (a != null) answers['${e.key}'] = a;
      }
    }
    return ExerciseDraft(
      startedAtMs: started,
      questionIds: [for (final id in ids) '$id'],
      answers: answers,
      flagged: {for (final f in (m['flagged'] as List? ?? const [])) '$f'},
      index: (m['index'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Where drafts are kept. The app uses [PrefsExerciseDraftStore]; tests
/// keep them in memory.
abstract class ExerciseDraftStore {
  Future<ExerciseDraft?> read(String exerciseId);
  Future<void> write(String exerciseId, ExerciseDraft draft);
  Future<void> clear(String exerciseId);
}

/// Drafts in the browser's / phone's local storage, per student, so a
/// shared computer never shows someone else's answers.
class PrefsExerciseDraftStore implements ExerciseDraftStore {
  PrefsExerciseDraftStore(this.uid);

  final String uid;

  String _key(String exerciseId) => 'exercise_draft_v1_${uid}_$exerciseId';

  @override
  Future<ExerciseDraft?> read(String exerciseId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(exerciseId));
      if (raw == null) return null;
      return ExerciseDraft.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String exerciseId, ExerciseDraft draft) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(exerciseId), jsonEncode(draft.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear(String exerciseId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(exerciseId));
    } catch (_) {}
  }
}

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
    ExerciseDraftStore? drafts,
    Duration Function()? elapsed,
    DateTime Function()? now,
    bool startTicker = true,
  })  : _source = source,
        _drafts = drafts,
        _elapsedOverride = elapsed,
        _now = now ?? DateTime.now,
        _startTicker = startTicker;

  final String exerciseId;
  final ExercisePlaySource _source;
  final ExerciseDraftStore? _drafts;
  final Duration Function()? _elapsedOverride;
  final DateTime Function() _now;
  final bool _startTicker;
  Timer? _ticker;
  bool _disposed = false;

  /// The clock runs from a fixed moment, not a stopwatch: a phone that
  /// sleeps or a page that reloads cannot stop it (owner 2026-12-16).
  DateTime? _startedAt;

  /// Answers came back from the device after a reload.
  bool restored = false;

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

  /// Stories (owner 2026-12-21): a reading text and its questions are one
  /// page; Next and Back move a page at a time.
  List<StoryPage?> get stories {
    final qs = questions;
    if (!identical(qs, _storiesOf)) {
      _storiesOf = qs;
      _stories = StoryPages.of(qs);
    }
    return _stories;
  }

  List<PlayQuestion>? _storiesOf;
  List<StoryPage?> _stories = const [];

  StoryPage? get storyPage =>
      currentIndex < stories.length ? stories[currentIndex] : null;

  /// The current page is the last one.
  bool get isLast => StoryPages.nextIndex(stories, currentIndex) >= questions.length;

  int? get limitSeconds {
    // One-attempt exams: the server clock (survives a reload).
    final remaining = session?.remainingSeconds;
    if (remaining != null) return remaining;
    // Practice: the package's limit, counted from the first start (a reload
    // keeps the start moment, so it does not give the time back).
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

  /// Answers not sent yet: leaving asks first (they stay on the device).
  bool get inProgress =>
      session != null && questions.isNotEmpty && !finished && answeredCount > 0;

  /// Which screen to show, in the order the checks must run.
  PlayView get view {
    if (loading) return PlayView.loading;
    if (notAssigned) return PlayView.notAssigned;
    if (legacy) return PlayView.legacy;
    if (attemptUsed) return PlayView.attemptUsed;
    if (peek != null && session == null) return PlayView.intro;
    if (loadError != null || hskSimulationInTests) return PlayView.loadFailed;
    if (session == null) return PlayView.notFound;
    if (questions.isEmpty) return PlayView.noQuestions;
    if (finished) return PlayView.result;
    return PlayView.question;
  }

  /// HSK marks of the result (null when not an HSK simulation).
  HskMarks? get hskMarks {
    final r = result;
    return r == null ? null : HskMarks.of(session?.category, r);
  }

  Duration get _elapsed {
    final o = _elapsedOverride;
    if (o != null) return o();
    final at = _startedAt;
    if (at == null) return Duration.zero;
    final d = _now().difference(at);
    return d.isNegative ? Duration.zero : d;
  }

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
    // A new numbered attempt never takes the answers of the one before.
    if (newAttempt) await _drafts?.clear(exerciseId);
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
    if (s.questions.isNotEmpty) {
      final draft = await _restoreDraft(s);
      if (_disposed) return;
      // A one-attempt exam keeps the server clock: it runs from now with the
      // time the server says is left. Practice runs from the first start.
      _startClock(s.remainingSeconds == null && draft != null
          ? DateTime.fromMillisecondsSinceEpoch(draft.startedAtMs)
          : _now());
      if (draft == null) _saveDraft();
    }
    _changed();
    // Opened again after the time ran out: send what was kept.
    if (s.questions.isNotEmpty) tick();
  }

  /// Puts back the answers kept on this device, when they belong to these
  /// questions and are recent enough.
  Future<ExerciseDraft?> _restoreDraft(ExercisePlaySession s) async {
    final store = _drafts;
    if (store == null) return null;
    final d = await store.read(exerciseId);
    if (d == null) return null;
    final age = _now().difference(DateTime.fromMillisecondsSinceEpoch(d.startedAtMs));
    final fresh = s.remainingSeconds != null || age < ExerciseDraft.maxAge;
    if (!d.fits(s.questions) || !fresh) {
      await store.clear(exerciseId);
      return null;
    }
    for (final q in s.questions) {
      final a = d.answers[q.id];
      if (a != null) s.answer(q, a);
    }
    flagged
      ..clear()
      ..addAll(d.flagged);
    currentIndex = d.index.clamp(0, s.questions.length - 1);
    restored = d.answers.isNotEmpty;
    return d;
  }

  void _saveDraft() {
    final store = _drafts;
    final s = session;
    final at = _startedAt;
    if (store == null || s == null || finished) return;
    unawaited(store.write(
      exerciseId,
      ExerciseDraft(
        startedAtMs: (at ?? _now()).millisecondsSinceEpoch,
        questionIds: [for (final q in s.questions) q.id],
        answers: Map.of(s.answers),
        flagged: Set.of(flagged),
        index: currentIndex,
      ),
    ));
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

  void _startClock(DateTime from) {
    _startedAt = from;
    elapsedSeconds = _elapsed.inSeconds;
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
    answerFor(question, answer);
  }

  /// A question of the page that is not the current one (a story's).
  void answerFor(PlayQuestion q, PlayAnswer? answer) {
    if (questions.isEmpty || finished) return;
    session!.answer(q, answer);
    _saveDraft();
    _changed();
  }

  /// The next page (after the whole story).
  void next() => goTo(StoryPages.nextIndex(stories, currentIndex));

  void goTo(int index) {
    if (index < 0 || index >= questions.length) return;
    currentIndex = index;
    _saveDraft();
    _changed();
  }

  void back() => goTo(StoryPages.previousIndex(stories, currentIndex));

  void toggleFlag(String questionId) {
    if (!flagged.remove(questionId)) flagged.add(questionId);
    _saveDraft();
    _changed();
  }

  Future<void> submit({bool timeUp = false}) async {
    if (submitting || result != null || session == null) return;
    _ticker?.cancel();
    finished = true;
    submitting = true;
    submitError = null;
    this.timeUp = this.timeUp || timeUp;
    elapsedSeconds = _elapsed.inSeconds;
    _changed();
    try {
      // Grading notifications are created server-side by the
      // onExerciseResultCreated function; students cannot write them.
      result = await session!.finish(durationSeconds: elapsedSeconds);
      // Sent: the device copy is no longer needed.
      await _drafts?.clear(exerciseId);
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
