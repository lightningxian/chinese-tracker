// Review 2026-12-09: the exercise player's rules, tested without Firebase or
// widgets through ExercisePlayViewModel and a fake data source.
import 'package:cloud_functions/cloud_functions.dart';
import 'package:chinese_tracker/features/student/exercise_play_view_model.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _exercise({bool package = true, int? limit}) => Exercise(
      id: 'ex1',
      title: 'Package',
      instructions: '',
      teacherId: 't1',
      questions: const [],
      order: 0,
      bankQuestionIds: package ? const ['q1', 'q2', 'q3'] : const [],
      timeLimitMinutes: limit,
    );

const _abc = ['a', 'b', 'c'];
const _questions = [
  PlayQuestion(id: 'q1', type: ExerciseType.multipleChoice, prompt: 'one', options: _abc),
  PlayQuestion(id: 'q2', type: ExerciseType.multipleChoice, prompt: 'two', options: _abc),
  PlayQuestion(id: 'q3', type: ExerciseType.multipleChoice, prompt: 'three', options: _abc),
];

class _FakeSession implements ExercisePlaySession {
  _FakeSession(this.exercise,
      {this.remainingSeconds, this.attemptNo, this.fail, this.failTimes});

  @override
  final Exercise exercise;
  @override
  final int? remainingSeconds;
  @override
  final int? attemptNo;
  final Object? fail;

  /// How often [fail] is thrown; null = every time.
  final int? failTimes;
  final sentIds = <String?>[];
  final Map<String, PlayAnswer> _answers = {};
  int finishCalls = 0;
  int? sentDuration;

  @override
  List<PlayQuestion> get questions => _questions;
  @override
  String get passage => '';
  @override
  ExerciseCategory get category => ExerciseCategory.exercise;
  @override
  Map<String, PlayAnswer> get answers => Map.unmodifiable(_answers);

  @override
  void answer(PlayQuestion question, PlayAnswer? answer) {
    if (answer == null) {
      _answers.remove(question.id);
    } else {
      _answers[question.id] = answer;
    }
  }

  @override
  Future<PlayResult> finish({required int durationSeconds, String? submitId}) async {
    finishCalls += 1;
    sentDuration = durationSeconds;
    sentIds.add(submitId);
    if (fail != null && finishCalls <= (failTimes ?? finishCalls)) throw fail!;
    return PlayResult(score: 67, correct: 2, total: 3, durationSeconds: durationSeconds);
  }
}

class _FakeSource implements ExercisePlaySource {
  _FakeSource({
    this.access = true,
    Exercise? exercise,
    this.peekResult,
    this.startError,
  }) : exercise = exercise ?? _exercise();

  final bool access;
  final Exercise? exercise;
  final ExercisePeek? peekResult;
  final Object? startError;
  _FakeSession? session;
  final starts = <bool>[];

  @override
  Future<bool> canAccess(String exerciseId) async => access;
  @override
  Future<Exercise?> getExercise(String exerciseId) async => exercise;
  @override
  Future<ExercisePeek> peek(Exercise exercise) async =>
      peekResult ??
      const ExercisePeek(
          category: ExerciseCategory.exercise, oneAttempt: false, questionCount: 3);
  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) async {
    starts.add(newAttempt);
    if (startError != null) throw startError!;
    return session ??= _FakeSession(exercise);
  }
}

class _MemoryDrafts implements ExerciseDraftStore {
  final Map<String, ExerciseDraft> kept = {};
  @override
  Future<ExerciseDraft?> read(String exerciseId) async => kept[exerciseId];
  @override
  Future<void> write(String exerciseId, ExerciseDraft draft) async =>
      kept[exerciseId] = draft;
  @override
  Future<void> clear(String exerciseId) async => kept.remove(exerciseId);
}

void main() {
  late Duration elapsed;
  ExercisePlayViewModel vm(_FakeSource source) => ExercisePlayViewModel(
        exerciseId: 'ex1',
        source: source,
        elapsed: () => elapsed,
        startTicker: false,
      )..retryPause = Duration.zero;

  setUp(() => elapsed = Duration.zero);
  _draftGroup();

  test('a student without the exercise sees "not assigned"', () async {
    final m = vm(_FakeSource(access: false));
    await m.load();
    expect(m.notAssigned, isTrue);
    expect(m.loading, isFalse);
    expect(m.session, isNull);
  });

  test('practice opens at question 1; answers, flags and moving around', () async {
    final m = vm(_FakeSource());
    await m.load();
    expect(m.questions, hasLength(3));
    expect(m.currentIndex, 0);
    expect(m.inProgress, isFalse, reason: 'nothing answered yet');

    m.answer(const PlayAnswer.index(1));
    expect(m.answeredCount, 1);
    expect(m.inProgress, isTrue);

    m.goTo(2);
    m.toggleFlag('q3');
    expect(m.flaggedNumbers, [3]);
    m.goTo(9); // out of range: ignored
    expect(m.currentIndex, 2);
    expect(m.isLast, isTrue);
    m.back();
    expect(m.currentIndex, 1);

    expect(m.unansweredCount, 2);
    m.toggleFlag('q3');
    expect(m.flaggedNumbers, isEmpty);
  });

  test('submit sends the time once and shows the result', () async {
    final source = _FakeSource();
    final m = vm(source);
    await m.load();
    m.answer(const PlayAnswer.index(0));
    elapsed = const Duration(seconds: 42);
    await m.submit();
    await m.submit(); // a second press changes nothing
    expect(source.session!.finishCalls, 1);
    expect(source.session!.sentDuration, 42);
    expect(m.result?.score, 67);
    expect(m.finished, isTrue);
    expect(m.inProgress, isFalse);
    m.answer(const PlayAnswer.index(2)); // after submit: ignored
    expect(m.answeredCount, 1);
  });

  test('the clock submits by itself when the time limit is reached', () async {
    final source = _FakeSource(exercise: _exercise(limit: 1));
    final m = vm(source);
    await m.load();
    expect(m.view, PlayView.intro, reason: 'the clock starts at Start');
    expect(source.starts, isEmpty);
    await m.startExam();
    expect(m.view, PlayView.question);
    expect(m.limitSeconds, 60);
    elapsed = const Duration(seconds: 30);
    m.tick();
    expect(m.elapsedSeconds, 30);
    expect(m.finished, isFalse);
    elapsed = const Duration(seconds: 60);
    m.tick();
    await Future<void>.delayed(Duration.zero);
    expect(m.timeUp, isTrue);
    expect(source.session!.finishCalls, 1);
  });

  test('a one-attempt exam waits on the start screen; a finished one starts a new attempt',
      () async {
    const finished = ExercisePeek(
      category: ExerciseCategory.hskSimulation,
      oneAttempt: true,
      questionCount: 3,
      started: true,
      finished: true,
      attemptNo: 1,
    );
    final source = _FakeSource(peekResult: finished);
    source.session = _FakeSession(_exercise(), remainingSeconds: 900);
    final m = vm(source);
    await m.load();
    expect(m.peek, isNotNull);
    expect(m.session, isNull);
    expect(source.starts, isEmpty, reason: 'no clock while reading the start screen');

    await m.startExam();
    expect(source.starts, [true]);
    expect(m.peek, isNull);
    expect(m.limitSeconds, 900, reason: 'the server clock wins');
  });

  test('a used attempt and the HSK-in-Tests refusal are told apart', () async {
    final used = vm(_FakeSource(
      startError: FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'used',
          details: {'reason': 'already-attempted'}),
    ));
    await used.load();
    expect(used.attemptUsed, isTrue);
    expect(used.loadError, isNull);

    final hsk = vm(_FakeSource(
      startError: FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'tests',
          details: {'reason': 'hsk-simulation-in-tests'}),
    ));
    await hsk.load();
    expect(hsk.hskSimulationInTests, isTrue);
    expect(hsk.attemptUsed, isFalse);
  });

  test('an old-format exercise is reported as legacy', () async {
    final m = vm(_FakeSource(
        exercise: _exercise(package: false),
        startError: const LegacyExerciseException()));
    await m.load();
    expect(m.legacy, isTrue);
  });

  test('a lost connection is tried four times with one id, then Try again', () async {
    final source = _FakeSource();
    final session = source.session = _FakeSession(_exercise(),
        failTimes: 4,
        fail: FirebaseFunctionsException(code: 'unavailable', message: 'UNAVAILABLE'));
    final m = vm(source);
    await m.load();
    m.answer(const PlayAnswer.index(0));
    await m.submit();
    expect(session.finishCalls, 4);
    expect(m.submitError, contains('No connection'), reason: 'plain words, not the code');
    expect(m.result, isNull);
    expect(m.submitting, isFalse);
    expect(m.answeredCount, 1);

    await m.submit();
    expect(m.result?.score, 67);
    expect(m.submitError, isNull);
    expect(session.sentIds.toSet(), hasLength(1), reason: 'the server saves it once');
    expect(session.sentIds.first, matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')));
  });

  test('a refusal is not tried again and keeps the server message', () async {
    final source = _FakeSource();
    source.session = _FakeSession(_exercise(),
        fail: FirebaseFunctionsException(code: 'failed-precondition', message: 'Start again.'));
    final m = vm(source);
    await m.load();
    await m.submit();
    expect(source.session!.finishCalls, 1);
    expect(m.submitError, 'Start again.');
  });

  test('a page that did not load is tried again', () async {
    final source = _FlakySource();
    final m = ExercisePlayViewModel(
        exerciseId: 'ex1', source: source, startTicker: false);
    await m.load();
    expect(m.view, PlayView.loadFailed);
    source.down = false;
    await m.retryLoad();
    expect(m.view, PlayView.question);
    expect(m.loadError, isNull);
  });

  test('a start that failed says so, and Try again starts it', () async {
    final source = _FlakySource(limit: 10)..down = false;
    final m = ExercisePlayViewModel(
        exerciseId: 'ex1', source: source, startTicker: false);
    await m.load();
    expect(m.view, PlayView.intro);
    source.down = true;
    await m.startExam();
    expect(m.view, PlayView.loadFailed);
    source.down = false;
    await m.retryLoad();
    expect(m.view, PlayView.question);
  });

  test('picking a number counts as a jump, also for the same question', () async {
    final m = vm(_FakeSource());
    await m.load();
    m.jumpTo(2);
    m.jumpTo(2);
    expect(m.currentIndex, 2);
    expect(m.jumps, 2);
    m.back();
    expect(m.jumps, 2);
  });

  test('My mistakes: nothing to practise', () async {
    final m = vm(_FakeSource(startError: const NoMistakesException()));
    await m.load();
    expect(m.view, PlayView.nothingLeft);
  });

  test('the screen to show follows the play state', () async {
    final m = vm(_FakeSource());
    expect(m.view, PlayView.loading);
    await m.load();
    expect(m.view, PlayView.question);
    await m.submit();
    expect(m.view, PlayView.result);

    final locked = vm(_FakeSource(access: false));
    await locked.load();
    expect(locked.view, PlayView.notAssigned);

    final legacy = vm(_FakeSource(
        exercise: _exercise(package: false),
        startError: const LegacyExerciseException()));
    await legacy.load();
    expect(legacy.view, PlayView.legacy);

    final missing = _FakeSource()..session = null;
    final gone = ExercisePlayViewModel(
        exerciseId: 'ex1',
        source: _NoExercise(missing),
        startTicker: false);
    await gone.load();
    expect(gone.view, PlayView.notFound);
  });

  group('HSK marks', () {
    PlayResult r(Map<String, SkillScore> s) =>
        PlayResult(score: 0, correct: 0, total: 0, bySkill: s);

    test('only for an HSK simulation with marks per part', () {
      final res = r({'reading': const SkillScore(correct: 1, total: 2)});
      expect(HskMarks.of(ExerciseCategory.exercise, res), isNull);
      expect(HskMarks.of(ExerciseCategory.hskSimulation, r({})), isNull);
      expect(HskMarks.of(ExerciseCategory.hskSimulation, res), isNotNull);
    });

    test('parts in HSK order, totals and the 60% pass line', () {
      final m = HskMarks.of(
        ExerciseCategory.hskSimulation,
        r({
          'typing': const SkillScore(correct: 1, total: 4), // 25
          'listening': const SkillScore(correct: 9, total: 10), // 90
          'reading': const SkillScore(correct: 13, total: 20), // 65
          'other': const SkillScore(correct: 1, total: 1),
        }),
      )!;
      expect([for (final p in m.parts) p.$1], ['listening', 'reading', 'typing']);
      expect(m.total, 180);
      expect(m.maxTotal, 300);
      expect(m.pass, 180);
      expect(m.passed, isTrue); // exactly on the line passes
      final two = HskMarks.of(
        ExerciseCategory.hskSimulation,
        r({
          'listening': const SkillScore(correct: 5, total: 10),
          'reading': const SkillScore(correct: 6, total: 10),
        }),
      )!;
      expect(two.pass, 120);
      expect(two.passed, isFalse);
    });
  });

}

/// A source whose exercise no longer exists.
class _NoExercise implements ExercisePlaySource {
  _NoExercise(this.inner);
  final _FakeSource inner;
  @override
  Future<bool> canAccess(String exerciseId) async => true;
  @override
  Future<Exercise?> getExercise(String exerciseId) async => null;
  @override
  Future<ExercisePeek> peek(Exercise exercise) => inner.peek(exercise);
  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) =>
      inner.start(exercise, newAttempt: newAttempt);

}

/// A source without a connection until [down] is false.
class _FlakySource extends _FakeSource {
  _FlakySource({int? limit}) : super(exercise: _exercise(limit: limit));
  bool down = true;
  @override
  Future<ExercisePlaySession> start(Exercise exercise, {bool newAttempt = false}) {
    if (down) throw FirebaseFunctionsException(code: 'unavailable', message: '');
    return super.start(exercise, newAttempt: newAttempt);
  }
}

void _draftGroup() {
  group('answers kept on the device (owner 2026-12-16)', () {
    late DateTime now;
    late _MemoryDrafts drafts;
    ExercisePlayViewModel kept(_FakeSource source) => ExercisePlayViewModel(
          exerciseId: 'ex1',
          source: source,
          drafts: drafts,
          now: () => now,
          startTicker: false,
        )..retryPause = Duration.zero;

    setUp(() {
      now = DateTime(2026, 12, 16, 10);
      drafts = _MemoryDrafts();
    });

    test('a reload puts back answers, flags and the question', () async {
      final first = kept(_FakeSource());
      await first.load();
      first.answer(const PlayAnswer.index(1));
      first.goTo(2);
      first.toggleFlag('q3');
      now = now.add(const Duration(minutes: 3));
      first.toggleFlag('q2');
      first.toggleFlag('q2');
      first.dispose();

      now = now.add(const Duration(hours: 20));
      final again = kept(_FakeSource());
      await again.load();
      expect(again.restored, isTrue);
      expect(again.session!.answers['q1']?.index, 1);
      expect(again.flagged, {'q3'});
      expect(again.currentIndex, 2);
      expect(again.elapsedSeconds, 180, reason: 'only the time it was open counts');
    });

    test('practice waits while the app is in the background; a time limit runs on', () async {
      final m = kept(_FakeSource());
      await m.load();
      now = now.add(const Duration(minutes: 1));
      m.setAway(true);
      now = now.add(const Duration(hours: 2));
      m.setAway(false);
      now = now.add(const Duration(minutes: 1));
      m.tick();
      expect(m.elapsedSeconds, 120);

      final timed = kept(_FakeSource(exercise: _exercise(limit: 30)));
      await timed.load();
      await timed.startExam();
      timed.setAway(true);
      now = now.add(const Duration(minutes: 5));
      timed.setAway(false);
      timed.tick();
      expect(timed.elapsedSeconds, 300);
    });

    test('a timed practice opened only to look is never sent', () async {
      final first = kept(_FakeSource(exercise: _exercise(limit: 10)));
      await first.load();
      await first.startExam();
      first.dispose();
      expect(drafts.kept, isEmpty);

      // A draft without answers of the app before this one.
      drafts.kept['ex1'] = ExerciseDraft(
          startedAtMs: now.millisecondsSinceEpoch, questionIds: const ['q1', 'q2', 'q3']);
      now = now.add(const Duration(hours: 2));
      final source = _FakeSource(exercise: _exercise(limit: 10));
      final again = kept(source);
      await again.load();
      expect(again.view, PlayView.intro);
      expect(source.starts, isEmpty);
      expect(drafts.kept, isEmpty);
    });

    test('an attempt sent without an answer keeps its id until it is changed', () async {
      final source = _FakeSource()
        ..session = _FakeSession(_exercise(), fail: Exception('offline'));
      final m = kept(source);
      await m.load();
      m.answer(const PlayAnswer.index(2));
      final id = drafts.kept['ex1']!.submitId;
      await m.submit();
      expect(source.session!.sentIds.single, id);
      expect(drafts.kept['ex1']!.sendTried, isTrue);
      m.dispose();

      final same = _FakeSource();
      final again = kept(same);
      await again.load();
      await again.submit();
      expect(same.session!.sentIds.single, id, reason: 'the server may have it already');

      drafts.kept['ex1'] = ExerciseDraft(
        startedAtMs: now.millisecondsSinceEpoch,
        questionIds: const ['q1', 'q2', 'q3'],
        answers: const {'q1': PlayAnswer.index(1)},
        submitId: id,
        sendTried: true,
      );
      final changed = kept(_FakeSource());
      await changed.load();
      changed.answer(const PlayAnswer.index(0));
      expect(drafts.kept['ex1']!.submitId, isNot(id));
      expect(drafts.kept['ex1']!.sendTried, isFalse);
    });

    test('an exam: answers of attempt 1 never go into attempt 2', () async {
      const running = ExercisePeek(
        category: ExerciseCategory.exam,
        oneAttempt: true,
        questionCount: 3,
        started: true,
      );
      _FakeSource exam(int no, {Object? fail}) => _FakeSource(peekResult: running)
        ..session = _FakeSession(_exercise(),
            remainingSeconds: 600, attemptNo: no, fail: fail);

      // Sent, but the answer of the server was lost.
      final first = kept(exam(1, fail: Exception('offline')));
      await first.load();
      first.answer(const PlayAnswer.index(1));
      await first.submit();
      final id = drafts.kept['ex1']!.submitId;
      expect(drafts.kept['ex1']!.attemptNo, 1);

      // Opened again while attempt 1 still runs: the answers are back.
      final same = kept(exam(1));
      await same.load();
      expect(same.session!.answers['q1']?.index, 1);

      // Attempt 2 was started on another device.
      final source = exam(2);
      final second = kept(source);
      await second.load();
      expect(second.view, PlayView.question);
      expect(second.session!.answers, isEmpty);
      expect(second.restored, isFalse);
      expect(drafts.kept, isEmpty);
      await second.submit();
      expect(source.session!.sentIds.single, isNot(id));
    });

    test('a reload does not give the time back; past the limit it sends', () async {
      final first = kept(_FakeSource(exercise: _exercise(limit: 10)));
      await first.load();
      await first.startExam();
      first.answer(const PlayAnswer.index(0));
      first.dispose();

      now = now.add(const Duration(minutes: 11));
      final source = _FakeSource(exercise: _exercise(limit: 10));
      final again = kept(source);
      await again.load();
      await pumpEventQueue();
      expect(again.timeUp, isTrue);
      expect(source.session!.finishCalls, 1);
      expect(source.session!.answers['q1']?.index, 0);
      expect(drafts.kept, isEmpty, reason: 'sent: the device copy goes');
    });

    test('a failed send keeps the device copy', () async {
      final source = _FakeSource()
        ..session = _FakeSession(_exercise(), fail: Exception('offline'));
      final m = kept(source);
      await m.load();
      m.answer(const PlayAnswer.index(2));
      await m.submit();
      expect(m.submitError, isNotNull);
      expect(drafts.kept['ex1']!.answers['q1']?.index, 2);
    });

    ExerciseDraft draft({
      Duration started = Duration.zero,
      Duration? answered,
      List<String> ids = const ['q1', 'q2', 'q3'],
      Map<String, PlayAnswer> answers = const {'q1': PlayAnswer.index(1)},
      int index = 0,
    }) =>
        ExerciseDraft(
          startedAtMs: now.subtract(started).millisecondsSinceEpoch,
          answeredAtMs:
              answered == null ? null : now.subtract(answered).millisecondsSinceEpoch,
          questionIds: ids,
          answers: answers,
          index: index,
        );

    test('practice keeps answers for 14 days from the last one', () async {
      drafts.kept['ex1'] =
          draft(started: const Duration(days: 20), answered: const Duration(days: 13));
      final m = kept(_FakeSource());
      await m.load();
      expect(m.restored, isTrue);
      expect(m.session!.answers['q1']?.index, 1);

      drafts.kept['ex1'] =
          draft(started: const Duration(days: 20), answered: const Duration(days: 15));
      final old = kept(_FakeSource());
      await old.load();
      expect(old.restored, isFalse);
      expect(old.session!.answers, isEmpty);
      expect(old.droppedAnswers, 0);
    });

    test('with a time limit a draft older than a day opens the start screen', () async {
      drafts.kept['ex1'] =
          draft(started: const Duration(hours: 25), answered: const Duration(hours: 1));
      final m = kept(_FakeSource(exercise: _exercise(limit: 10)));
      await m.load();
      expect(m.view, PlayView.intro);
      expect(drafts.kept, isEmpty);
    });

    test('a changed package keeps the answers that still belong', () async {
      drafts.kept['ex1'] = draft(
        ids: const ['gone', 'q3', 'q2', 'q1'],
        answers: const {
          'gone': PlayAnswer.index(0),
          'q3': PlayAnswer.index(2),
          'q2': PlayAnswer.index(7), // that choice is gone
          'q1': PlayAnswer.text('你好'), // it was a typed question
        },
        index: 1,
      );
      final m = kept(_FakeSource());
      await m.load();
      expect(m.session!.answers.keys, ['q3']);
      expect(m.droppedAnswers, 3);
      expect(m.restored, isTrue);
      expect(m.currentIndex, 2, reason: 'the same question at its new place');
    });

    test('nothing of a timed draft fits any more: the start screen, no clock', () async {
      drafts.kept['ex1'] =
          draft(ids: const ['x'], answers: const {'x': PlayAnswer.index(0)});
      final m = kept(_FakeSource(exercise: _exercise(limit: 10)));
      await m.load();
      expect(m.view, PlayView.intro);
      expect(m.droppedAnswers, 1);
    });

    test('draft survives a round trip through JSON', () {
      const d = ExerciseDraft(
        startedAtMs: 5,
        answeredAtMs: 9,
        spentSeconds: 60,
        submitId: 'abcdefgh1',
        attemptNo: 2,
        sendTried: true,
        questionIds: ['a', 'b'],
        answers: {
          'a': PlayAnswer.order(['x', 'y']),
          'b': PlayAnswer.text('你好'),
        },
        flagged: {'b'},
        index: 1,
      );
      final back = ExerciseDraft.fromJson(d.toJson())!;
      expect(back.answers['a']?.order, ['x', 'y']);
      expect(back.answers['b']?.text, '你好');
      expect(back.flagged, {'b'});
      expect(back.index, 1);
      expect(back.answeredAtMs, 9);
      expect(back.spentSeconds, 60);
      expect(back.submitId, 'abcdefgh1');
      expect(back.attemptNo, 2);
      expect(back.sendTried, isTrue);
    });
  });

  // Owner 2026-12-22: My mistakes looked at as a real student.
  test('refused in a preview is not "not assigned to you"', () async {
    Future<ExercisePlayViewModel> load(Object? details) async {
      final m = ExercisePlayViewModel(
        exerciseId: 'ex1',
        startTicker: false,
        source: _FakeSource(
            startError: FirebaseFunctionsException(
                code: 'permission-denied', message: 'No.', details: details)),
      );
      addTearDown(m.dispose);
      await m.load();
      return m;
    }

    final refused = await load({'reason': 'preview'});
    expect(refused.view, PlayView.loadFailed);
    expect(refused.loadError, contains('only a preview'));
    expect((await load(null)).view, PlayView.notAssigned);
  });
}
