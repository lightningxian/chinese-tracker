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

const _questions = [
  PlayQuestion(id: 'q1', type: ExerciseType.multipleChoice, prompt: 'one'),
  PlayQuestion(id: 'q2', type: ExerciseType.multipleChoice, prompt: 'two'),
  PlayQuestion(id: 'q3', type: ExerciseType.multipleChoice, prompt: 'three'),
];

class _FakeSession implements ExercisePlaySession {
  _FakeSession(this.exercise, {this.remainingSeconds, this.fail});

  @override
  final Exercise exercise;
  @override
  final int? remainingSeconds;
  final Object? fail;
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
  Future<PlayResult> finish({required int durationSeconds}) async {
    finishCalls += 1;
    sentDuration = durationSeconds;
    if (fail != null) throw fail!;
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
      );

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
    expect(m.submitNeedsConfirm, isTrue);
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

  test('a failed submit keeps the answers and shows the server message', () async {
    final source = _FakeSource();
    source.session = _FakeSession(_exercise(),
        fail: FirebaseFunctionsException(code: 'unavailable', message: 'offline'));
    final m = vm(source);
    await m.load();
    m.answer(const PlayAnswer.index(0));
    await m.submit();
    expect(m.submitError, 'offline');
    expect(m.result, isNull);
    expect(m.submitting, isFalse);
    expect(m.answeredCount, 1);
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

  test('recordings: the part recording keeps playing across its questions', () {
    final t = PlayAudioTracker();
    const a1 = PlayQuestion(id: '1', type: ExerciseType.listening, prompt: '',
        sectionAudioUrl: 'part1.mp3');
    const a2 = PlayQuestion(id: '2', type: ExerciseType.listening, prompt: '',
        sectionAudioUrl: 'part1.mp3', audioUrl: 'q2.mp3');
    const b1 = PlayQuestion(id: '3', type: ExerciseType.multipleChoice,
        prompt: '');
    expect(t.next(a1), (section: 'part1.mp3', question: null));
    expect(t.next(a2), (section: null, question: 'q2.mp3'));
    expect(t.next(a2), (section: null, question: null));
    // Leaving the part stops both players ('' = stop).
    expect(t.next(b1), (section: '', question: ''));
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
        );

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
      first.dispose();

      now = now.add(const Duration(minutes: 3));
      final again = kept(_FakeSource());
      await again.load();
      expect(again.restored, isTrue);
      expect(again.session!.answers['q1']?.index, 1);
      expect(again.flagged, {'q3'});
      expect(again.currentIndex, 2);
      expect(again.elapsedSeconds, 180, reason: 'the clock runs from the first start');
    });

    test('a reload does not give the time back; past the limit it sends', () async {
      final first = kept(_FakeSource(exercise: _exercise(limit: 10)));
      await first.load();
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

    test('an old draft or a changed package is dropped', () async {
      drafts.kept['ex1'] = ExerciseDraft(
        startedAtMs: now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
        questionIds: const ['q1', 'q2', 'q3'],
        answers: const {'q1': PlayAnswer.index(1)},
      );
      final m = kept(_FakeSource());
      await m.load();
      expect(m.restored, isFalse);
      expect(m.session!.answers, isEmpty);

      drafts.kept['ex1'] = ExerciseDraft(
        startedAtMs: now.millisecondsSinceEpoch,
        questionIds: const ['q1', 'qX'],
        answers: const {'q1': PlayAnswer.index(1)},
      );
      final n = kept(_FakeSource());
      await n.load();
      expect(n.restored, isFalse);
    });

    test('draft survives a round trip through JSON', () {
      const d = ExerciseDraft(
        startedAtMs: 5,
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
    });
  });
}
