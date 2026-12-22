import 'dart:async';
import 'dart:convert';
import 'dart:math';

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

/// Which screen the player shows.
enum PlayView {
  loading,
  notAssigned,
  legacy,
  attemptUsed,

  /// The start screen of a package with a clock (exam or time limit).
  intro,

  /// My mistakes: nothing to practise now.
  nothingLeft,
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

/// What a student has done in an exercise that is not sent yet: kept on
/// the device so a reload, a closed tab or a phone that drops the page does
/// not lose the answers (owner 2026-12-16).
@immutable
class ExerciseDraft {
  const ExerciseDraft({
    required this.startedAtMs,
    required this.questionIds,
    this.answeredAtMs,
    this.spentSeconds = 0,
    this.submitId = '',
    this.attemptNo,
    this.sendTried = false,
    this.answers = const {},
    this.flagged = const {},
    this.index = 0,
  });

  /// When the questions first appeared: a time limit runs from here.
  final int startedAtMs;

  /// The last answer; null in drafts from before 2026-12-22.
  final int? answeredAtMs;

  /// Without a time limit: how long the exercise was open so far.
  final int spentSeconds;

  /// Names the attempt on the server, so a repeated send counts once.
  final String submitId;

  /// Which attempt of an exam the answers belong to; null for practice.
  final int? attemptNo;

  /// It was sent, but no answer came back.
  final bool sendTried;

  /// The questions it belongs to, in the order they were shown.
  final List<String> questionIds;
  final Map<String, PlayAnswer> answers;
  final Set<String> flagged;
  final int index;

  /// With a time limit: a day from the start.
  static const timedMaxAge = Duration(hours: 24);

  /// Without one: 14 days from the last answer (owner 2026-12-22).
  static const practiceMaxAge = Duration(days: 14);

  bool isFresh(DateTime now, {required bool timed}) {
    final from = timed ? startedAtMs : answeredAtMs ?? startedAtMs;
    return now.difference(DateTime.fromMillisecondsSinceEpoch(from)) <
        (timed ? timedMaxAge : practiceMaxAge);
  }

  Map<String, dynamic> toJson() => {
        'startedAtMs': startedAtMs,
        if (answeredAtMs != null) 'answeredAtMs': answeredAtMs,
        'spentSeconds': spentSeconds,
        if (submitId.isNotEmpty) 'submitId': submitId,
        if (attemptNo != null) 'attemptNo': attemptNo,
        if (sendTried) 'sendTried': true,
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
      answeredAtMs: (m['answeredAtMs'] as num?)?.toInt(),
      spentSeconds: (m['spentSeconds'] as num?)?.toInt() ?? 0,
      submitId: m['submitId'] as String? ?? '',
      attemptNo: (m['attemptNo'] as num?)?.toInt(),
      sendTried: m['sendTried'] == true,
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

/// Where [ExercisePlayViewModel] gets its data. The app uses
/// [FirebaseExercisePlaySource] for a package and [MistakesPlaySource] for
/// My mistakes; tests pass a fake.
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

/// My mistakes (owner 2026-12-22): the same player with the questions of
/// `startMistakes`: those of one own result ([resultId]) or the ones due.
class MistakesPlaySource implements ExercisePlaySource {
  MistakesPlaySource({this.resultId, ExercisePlayService? play})
      : _play = play ?? ExercisePlayService();

  final String? resultId;
  final ExercisePlayService _play;

  @override
  Future<bool> canAccess(String exerciseId) async => true;

  /// No document behind it: a stand-in the session replaces.
  @override
  Future<Exercise?> getExercise(String exerciseId) async => const Exercise(
      id: '', title: '', instructions: '', teacherId: '', questions: [], order: 0);

  @override
  Future<ExercisePeek> peek(Exercise exercise) async => const ExercisePeek(
      category: ExerciseCategory.exercise, oneAttempt: false, questionCount: 0);

  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) =>
      _play.startMistakes(resultId: resultId);
}

/// Review 2026-12-09: the state and rules of playing one exercise, moved out
/// of `ExerciseScreen` (which keeps the layout, dialogs and audio players).
///
/// The student answers every question first, moving back and forth freely,
/// and submits once; the session scores the attempt on the server. With a
/// time limit (the package's, or the server clock of a one-attempt exam) it
/// submits by itself at zero, and it waits on a start screen ([peek]) so the
/// clock does not run while the student reads it. Without one, the clock
/// only counts the time the exercise is open.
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

  /// The clock runs from a fixed moment, not a stopwatch: with a time limit,
  /// a phone that sleeps or a page that reloads cannot stop it (owner
  /// 2026-12-16). Null while practice without a limit is paused.
  DateTime? _startedAt;

  /// Practice without a limit: seconds from before this opening or pause.
  int _spentBefore = 0;

  /// The first start of the attempt and its last answer (kept in the draft).
  DateTime? _firstStart;
  DateTime? _answeredAt;

  /// One id per attempt: the server saves an attempt once, however often it
  /// is sent.
  String _submitId = newSubmitId();
  bool _sendTried = false;

  /// Answers came back from the device after a reload.
  bool restored = false;

  /// Kept answers whose question is gone or changed since.
  int droppedAnswers = 0;

  ExercisePlaySession? session;
  bool loading = true;
  bool notAssigned = false;
  bool legacy = false;

  /// A one-attempt exam that is over (opened again, or submitted twice).
  bool attemptUsed = false;

  /// HSK simulations are taken in Tests with a token (2026-11-16).
  bool hskSimulationInTests = false;
  String? loadError;

  /// My mistakes: nothing to practise now.
  bool nothingLeft = false;

  /// A clock not started yet: the start screen is showing.
  ExercisePeek? peek;
  Exercise? pendingExercise;

  int currentIndex = 0;

  /// Counts [jumpTo]: asking for the same question again scrolls to it again.
  int jumps = 0;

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

  /// An exam (one attempt at a time): the recording has no seek or speed.
  bool get isExam => switch (session?.category) {
        ExerciseCategory.exam || ExerciseCategory.hskSimulation => true,
        _ => false,
      };

  /// Answers not sent yet: leaving asks first (they stay on the device).
  bool get inProgress =>
      session != null && questions.isNotEmpty && !finished && answeredCount > 0;

  /// Which screen to show, in the order the checks must run.
  PlayView get view {
    if (loading) return PlayView.loading;
    if (notAssigned) return PlayView.notAssigned;
    if (legacy) return PlayView.legacy;
    if (attemptUsed) return PlayView.attemptUsed;
    if (nothingLeft) return PlayView.nothingLeft;
    if (loadError != null || hskSimulationInTests) return PlayView.loadFailed;
    if (peek != null && session == null) return PlayView.intro;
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
    final before = Duration(seconds: _spentBefore);
    final at = _startedAt;
    if (at == null) return before;
    final d = _now().difference(at);
    return d.isNegative ? before : before + d;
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
          return _showIntro(p, ex);
        }
        // A practice package with a time limit: the clock starts at Start.
        // Answers kept from earlier today go on where they were.
        if (!p.oneAttempt && _minutesOf(p, ex) != null) {
          final kept = await _drafts?.read(exerciseId);
          if (kept == null ||
              kept.answers.isEmpty ||
              !kept.isFresh(_now(), timed: true)) {
            await _drafts?.clear(exerciseId);
            return _showIntro(p, ex);
          }
          return await _open(ex, resumed: p);
        }
      }
      await _open(ex);
    } on NoMistakesException {
      loading = false;
      nothingLeft = true;
      _changed();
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

  static int? _minutesOf(ExercisePeek p, Exercise ex) {
    final minutes = p.timeLimitMinutes ?? ex.timeLimitMinutes;
    return minutes == null || minutes <= 0 ? null : minutes;
  }

  void _showIntro(ExercisePeek p, Exercise ex) {
    peek = p;
    pendingExercise = ex;
    session = null;
    loading = false;
    _changed();
  }

  /// "Try again" after the exercise could not be loaded.
  Future<void> retryLoad() async {
    if (loading) return;
    // The start screen was already read: go on from its Start button.
    if (peek != null) return startExam();
    loading = true;
    loadError = null;
    _changed();
    await load();
  }

  /// Start button of the start screen.
  Future<void> startExam() async {
    final ex = pendingExercise;
    if (ex == null || loading) return;
    final newAttempt = peek?.finished == true;
    loading = true;
    loadError = null;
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

  /// [resumed]: a timed practice whose answers are on this device; when none
  /// of them fits any more, its start screen shows instead.
  Future<void> _open(Exercise ex, {bool newAttempt = false, ExercisePeek? resumed}) async {
    final s = await _source.start(ex, newAttempt: newAttempt);
    if (_disposed) return;
    session = s;
    currentIndex = 0;
    if (s.questions.isNotEmpty) {
      final draft = await _restoreDraft(s);
      if (_disposed) return;
      if (draft == null && resumed != null) return _showIntro(resumed, ex);
      final start = draft == null
          ? _now()
          : DateTime.fromMillisecondsSinceEpoch(draft.startedAtMs);
      _firstStart = start;
      // The package's own limit runs from the first start. An exam has the
      // server clock: from now, with the time the server says is left.
      // Without a limit the clock goes on from the time spent so far.
      final ownLimit = limitSeconds != null && s.remainingSeconds == null;
      if (limitSeconds == null) _spentBefore = draft?.spentSeconds ?? 0;
      _startClock(ownLimit ? start : _now());
    }
    peek = null;
    loading = false;
    _changed();
    // Opened again after the time ran out: send what was kept.
    if (s.questions.isNotEmpty) tick();
  }

  /// Puts back the answers kept on this device when they are recent enough.
  /// Answers of questions that left the package (or whose choices changed)
  /// are dropped and counted; a draft without answers is dropped as a whole.
  Future<ExerciseDraft?> _restoreDraft(ExercisePlaySession s) async {
    final store = _drafts;
    if (store == null) return null;
    final d = await store.read(exerciseId);
    if (d == null) return null;
    // Of another attempt of this exam (the next one was started on another
    // device): its answers and its submit id must not go into this one.
    if (d.attemptNo != null && s.attemptNo != null && d.attemptNo != s.attemptNo) {
      await store.clear(exerciseId);
      return null;
    }
    final fresh = s.remainingSeconds != null ||
        d.isFresh(_now(), timed: limitSeconds != null);
    final kept = {
      if (fresh)
        for (final q in s.questions)
          if (d.answers[q.id] case final a? when _fits(q, a)) q: a,
    };
    if (fresh) droppedAnswers = d.answers.length - kept.length;
    if (kept.isEmpty) {
      await store.clear(exerciseId);
      return null;
    }
    kept.forEach(s.answer);
    final ids = {for (final q in s.questions) q.id};
    flagged
      ..clear()
      ..addAll(d.flagged.where(ids.contains));
    // The same question, wherever it stands now.
    final at = d.index >= 0 && d.index < d.questionIds.length
        ? s.questions.indexWhere((q) => q.id == d.questionIds[d.index])
        : -1;
    currentIndex = at < 0 ? 0 : at;
    if (d.submitId.isNotEmpty) _submitId = d.submitId;
    _sendTried = d.sendTried;
    _answeredAt = DateTime.fromMillisecondsSinceEpoch(d.answeredAtMs ?? d.startedAtMs);
    restored = true;
    return d;
  }

  /// A kept answer still belongs to the question as it is now.
  static bool _fits(PlayQuestion q, PlayAnswer a) {
    final index = a.index;
    if (index != null) {
      return !q.isTyped && !q.isCompose && index >= 0 && index < q.options.length;
    }
    if (a.order case final order?) return q.isCompose && order.every(q.segments.contains);
    return q.isTyped;
  }

  void _saveDraft() {
    final store = _drafts;
    final s = session;
    if (store == null || s == null || finished) return;
    // Nothing answered: nothing worth keeping.
    if (s.answers.isEmpty) {
      unawaited(store.clear(exerciseId));
      return;
    }
    unawaited(store.write(
      exerciseId,
      ExerciseDraft(
        startedAtMs: (_firstStart ?? _now()).millisecondsSinceEpoch,
        answeredAtMs: _answeredAt?.millisecondsSinceEpoch,
        spentSeconds: limitSeconds == null ? _elapsed.inSeconds : 0,
        submitId: _submitId,
        attemptNo: s.attemptNo,
        sendTried: _sendTried,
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
    notAssigned = e.code == 'permission-denied' && reason != 'preview';
    loadError = attemptUsed || hskSimulationInTests ? null : _message(e);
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

  /// The app went to the background or came back. Only practice without a
  /// time limit waits; a time limit keeps running.
  void setAway(bool away) {
    if (session == null || finished || limitSeconds != null) return;
    if (away && _startedAt != null) {
      _spentBefore = _elapsed.inSeconds;
      _startedAt = null;
      _saveDraft();
    } else if (!away && _startedAt == null) {
      _startedAt = _now();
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
    _answeredAt = _now();
    // Sent before without an answer from the server, and changed since: this
    // is another attempt, or the server would return the one it may have.
    if (_sendTried) {
      _sendTried = false;
      _submitId = newSubmitId();
    }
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

  /// To a question picked by its number (the map, "Go to question n").
  void jumpTo(int index) {
    jumps++;
    goTo(index);
  }

  void back() => goTo(StoryPages.previousIndex(stories, currentIndex));

  void toggleFlag(String questionId) {
    if (!flagged.remove(questionId)) flagged.add(questionId);
    _saveDraft();
    _changed();
  }

  /// Waits between the tries of a send; tests set it to zero.
  @visibleForTesting
  Duration retryPause = const Duration(seconds: 2);

  /// A failure worth trying again: the request did not reach the server or
  /// its answer did not come back.
  static bool isConnectionError(Object e) {
    if (e is FirebaseFunctionsException) {
      return const {'unavailable', 'deadline-exceeded', 'internal', 'unknown', 'cancelled'}
          .contains(e.code);
    }
    return e is TimeoutException;
  }

  static String _message(Object e) => friendlyError(e is FirebaseFunctionsException &&
          const {'unavailable', 'deadline-exceeded'}.contains(e.code)
      ? TimeoutException(null)
      : e);

  /// 24 letters and digits, different for every attempt.
  static String newSubmitId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return [for (var i = 0; i < 24; i++) chars[random.nextInt(chars.length)]].join();
  }

  /// Sends the attempt. A lost connection is tried again a few times; the
  /// answers stay on the device until the server has them.
  Future<void> submit({bool timeUp = false}) async {
    if (submitting || result != null || session == null) return;
    _ticker?.cancel();
    if (!finished) {
      elapsedSeconds = _elapsed.inSeconds;
      _sendTried = true;
      _saveDraft();
    }
    finished = true;
    submitting = true;
    submitError = null;
    this.timeUp = this.timeUp || timeUp;
    _changed();
    for (var attempt = 0; attempt < 4; attempt++) {
      if (attempt > 0) await Future<void>.delayed(retryPause * attempt);
      if (_disposed) return;
      try {
        // Grading notifications are created server-side by the
        // onExerciseResultCreated function; students cannot write them.
        result = await session!.finish(durationSeconds: elapsedSeconds, submitId: _submitId);
        submitError = null;
        // Sent: the device copy is no longer needed.
        await _drafts?.clear(exerciseId);
        break;
      } catch (e) {
        debugPrint('exercise send: $e');
        submitError = _message(e);
        if (!isConnectionError(e)) break;
      }
    }
    submitting = false;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
