// Owner 2026-12-22: comment and corrected text on the marking screen.
import 'package:chinese_tracker/features/tests/marking_screen.dart';
import 'package:chinese_tracker/services/marking_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service implements MarkingService {
  final calls = <Map<String, Object>>[];
  Object? failWith;

  @override
  Future<double> markTyped(String itemId, String decision,
      {String comment = '', String correction = ''}) async {
    calls.add({
      'item': itemId,
      'decision': decision,
      'comment': comment,
      'correction': correction,
    });
    return 1;
  }

  @override
  Future<double> markRubric(String itemId,
      {required int grammar,
      required int vocabulary,
      required int content,
      String comment = '',
      String correction = ''}) async {
    if (failWith != null) throw failWith!;
    calls.add({
      'item': itemId,
      'rubric': (grammar, vocabulary, content),
      'comment': comment,
      'correction': correction,
    });
    return 8;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ready phrases go under what is there, once', () {
    final d = MarkingDraft()..comment = 'Nice start. ';
    d
      ..addPhrase('Check the tones.')
      ..addPhrase('Check the word order.')
      ..addPhrase('Check the tones.');
    expect(d.comment, 'Nice start.\nCheck the tones.\nCheck the word order.');
    expect((MarkingDraft()..addPhrase('Good work!')).comment, 'Good work!');
  });

  test('what was typed survives closing the answer and a failed save',
      () async {
    final service = _Service()..failWith = StateError('offline');
    final vm = MarkingViewModel(service: service);
    vm.toggle('m1');
    vm.draftOf('m1')
      ..grammar = 30
      ..vocabulary = 20
      ..content = 25
      ..comment = 'Good'
      ..correction = '我喜欢喝茶。';
    vm
      ..toggle('m1')
      ..toggle('m1');
    expect(vm.draftOf('m1').rubricTotal, 75);
    await expectLater(vm.markRubric('m1'), throwsStateError);
    expect(vm.savingId, isNull);
    expect(vm.draftOf('m1').comment, 'Good');

    service.failWith = null;
    await vm.markRubric('m1');
    expect(service.calls.single, {
      'item': 'm1',
      'rubric': (30, 20, 25),
      'comment': 'Good',
      'correction': '我喜欢喝茶。',
    });
    expect(vm.openId, isNull);
    // Marked: the next answer starts empty.
    expect(vm.draftOf('m1').comment, isEmpty);
    vm.dispose();
  });

  test('a typed answer sends the comment too', () async {
    final service = _Service();
    final vm = MarkingViewModel(service: service);
    vm.draftOf('m2').comment = 'Tone 3, not 4';
    await vm.markTyped('m2', 'keep');
    expect(service.calls.single['decision'], 'keep');
    expect(service.calls.single['comment'], 'Tone 3, not 4');
    vm.dispose();
  });
}
