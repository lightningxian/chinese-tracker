import 'dart:async';

import 'package:chinese_tracker/features/tests/test_player_screen.dart';
import 'package:chinese_tracker/models/test_track.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:chinese_tracker/services/test_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner 2026-12-16 ("make the test available, test on Monday"): a lost
/// connection while sending a part is tried again, then waits for "Send
/// again" with the answers kept; a part closed by the clock says so; saved
/// answers belong to one sitting of one student.

const _facts = TestFacts(
  codeId: 'C1',
  code: 'C1',
  family: TestFamily.hsk,
  level: 'HSK 3',
  levelKey: '3',
  parts: [],
  passMark: 180,
  partClocks: true,
);

PlayQuestion _q(String id) => PlayQuestion.fromServer({
      'id': id,
      'type': 'multiple_choice',
      'prompt': '?',
      'options': ['a', 'b', 'c'],
    });

TestStep _part(int index, {String attempt = 'C1_u1'}) => TestStep(
      facts: _facts,
      finished: false,
      attemptId: attempt,
      partIndex: index,
      partCount: 3,
      questions: [_q('q${index}a'), _q('q${index}b')],
      secondsLeft: 600,
      partSeconds: 600,
    );

FirebaseFunctionsException _err(String code, [String? reason]) =>
    FirebaseFunctionsException(
      code: code,
      message: code,
      details: reason == null ? null : {'reason': reason},
    );

class _FakeBackend implements TestPlayBackend {
  _FakeBackend(this.opening);

  TestStep opening;

  /// What each submit does, in order: a step to return or an error.
  final List<Object> submits = [];

  /// What a reload (`start` after a failed send) does.
  Object? reload;
  int submitCalls = 0;
  final sent = <Map<String, PlayAnswer>>[];

  @override
  bool get isVisitor => false;

  @override
  Future<TestFacts> peek(String token) async => _facts;

  bool _opened = false;

  @override
  Future<TestStep> start({String? token, String? codeId}) async {
    if (!_opened) {
      _opened = true;
      return opening;
    }
    final r = reload;
    if (r is TestStep) return r;
    throw r ?? _err('unavailable');
  }

  @override
  Future<TestStep> submitPart(
      String codeId, int partIndex, Map<String, PlayAnswer> answers) async {
    submitCalls++;
    sent.add(answers);
    final next = submits.isEmpty ? _err('unavailable') : submits.removeAt(0);
    if (next is TestStep) return next;
    throw next;
  }

  @override
  Future<void> reportEvent(String codeId, {required bool left}) async {}

  @override
  Stream<TestAttempt?> watchAttempt(String id) => const Stream.empty();
}

Future<TestPlayerViewModel> _open(_FakeBackend b) async {
  final vm = TestPlayerViewModel(b, codeId: 'C1')..retryPause = Duration.zero;
  for (var i = 0; i < 50 && vm.phase != TestPlayerPhase.playing; i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(vm.phase, TestPlayerPhase.playing);
  return vm;
}

Future<void> _settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a lost connection is tried again and the next part opens', () async {
    final b = _FakeBackend(_part(0))
      ..submits.addAll([_err('unavailable'), _err('internal'), _part(1)]);
    final vm = await _open(b);
    vm.answer(vm.questions.first, const PlayAnswer.index(1));
    await vm.submitPart(timeUp: true);
    expect(b.submitCalls, 3);
    expect(vm.phase, TestPlayerPhase.playing);
    expect(vm.step!.partIndex, 1);
    expect(b.sent.last.keys, ['q0a']);
  });

  test('no connection at all: Send again, answers kept on the device',
      () async {
    final b = _FakeBackend(_part(0));
    final vm = await _open(b);
    vm.answer(vm.questions.first, const PlayAnswer.index(2));
    await _settle();
    await vm.submitPart(timeUp: true);
    expect(vm.phase, TestPlayerPhase.sendFailed);
    expect(b.submitCalls, 4);
    final kept = await TestService.keptAnswers('C1_u1', 0);
    expect(kept.keys, ['q0a']);

    // The connection is back: Send again sends the same answers.
    b.submits.add(_part(1));
    await vm.submitPart(timeUp: true);
    expect(vm.phase, TestPlayerPhase.playing);
    expect(vm.step!.partIndex, 1);
    expect(b.sent.last.keys, ['q0a']);
    expect(await TestService.keptAnswers('C1_u1', 0), isEmpty);
  });

  test('a part the server closed: reload and say the time was up', () async {
    final b = _FakeBackend(_part(0))
      ..submits.add(_err('failed-precondition', 'part-closed'))
      ..reload = _part(1);
    final vm = await _open(b);
    await vm.submitPart(timeUp: true);
    expect(b.submitCalls, 1, reason: 'a refusal is not tried again');
    expect(vm.step!.partIndex, 1);
    expect(vm.partNotice?.partNo, 1);
    expect(vm.partNotice?.byClock, isTrue);
  });

  test('the student sends a part: the notice is not "time is up"', () async {
    final b = _FakeBackend(_part(0))..submits.add(_part(1));
    final vm = await _open(b);
    // canMoveOn: no recording in this part.
    await vm.submitPart();
    expect(vm.partNotice?.byClock, isFalse);
    expect(vm.partNoticeSerial, 1);
  });

  test('saved answers belong to one sitting of one student', () async {
    final first = await _open(_FakeBackend(_part(0, attempt: 'C1_u1')));
    first.answer(first.questions.first, const PlayAnswer.index(0));
    await _settle();
    final other = await _open(_FakeBackend(_part(0, attempt: 'C1_u2')));
    expect(other.answers, isEmpty);
    final again = await _open(_FakeBackend(_part(0, attempt: 'C1_u1')));
    expect(again.answers.keys, ['q0a']);
  });

  test('which failures are worth another try', () {
    expect(TestPlayerViewModel.isConnectionError(_err('unavailable')), isTrue);
    expect(TestPlayerViewModel.isConnectionError(_err('internal')), isTrue);
    expect(TestPlayerViewModel.isConnectionError(TimeoutException('x')), isTrue);
    expect(
        TestPlayerViewModel.isConnectionError(
            _err('failed-precondition', 'part-closed')),
        isFalse);
  });
}
