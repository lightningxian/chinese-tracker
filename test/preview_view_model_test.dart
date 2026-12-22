// Preview (owner 2026-12-22): the list of the admin's own preview accounts.
import 'dart:async';

import 'package:chinese_tracker/core/session/preview_session.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';
import 'package:chinese_tracker/features/admin/preview/preview_view_model.dart';
import 'package:chinese_tracker/services/preview_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends Fake implements PreviewService {
  final list = StreamController<List<PreviewAccount>>();
  final calls = <String>[];
  Object? fail;
  Completer<void>? hold;

  @override
  Stream<List<PreviewAccount>> watchAccounts(String adminUid) {
    calls.add('watch $adminUid');
    return list.stream;
  }

  @override
  Future<String> createAccount({
    required PreviewKind kind,
    String name = '',
    String nameChinese = '',
    String level = '',
  }) async {
    calls.add('create ${kind.name}|$name|$nameChinese|$level');
    await hold?.future;
    if (fail case final e?) throw e;
    return 'new';
  }

  @override
  Future<void> removeAccount(String id) async {
    calls.add('remove $id');
    await hold?.future;
    if (fail case final e?) throw e;
  }
}

PreviewAccount _student(int n, {String level = 'HSK 1'}) => PreviewAccount(
    id: 's$n', kind: PreviewKind.student, name: 'Admin Student', level: level);

void main() {
  late _Service service;
  late PreviewViewModel vm;

  setUp(() {
    LoadErrors.quiet = true;
    service = _Service();
    vm = PreviewViewModel(adminUid: 'admin1', service: service)..start();
  });
  tearDown(LoadErrors.reset);

  test('lists only this admin\'s accounts; not loaded is not "none"', () async {
    expect(service.calls, ['watch admin1']);
    expect(vm.accounts, isNull);
    expect(vm.canAdd, isFalse);
    service.list.add([]);
    await pumpEventQueue();
    expect(vm.accounts, isEmpty);
    expect(vm.canAdd, isTrue);
  });

  test('a list that cannot be read says why', () async {
    service.list.addError(StateError('No list'));
    await pumpEventQueue();
    expect(vm.loadError, 'No list');
    expect(vm.accounts, isNull);
  });

  test('stops at six accounts', () async {
    service.list.add([for (var i = 0; i < 5; i++) _student(i)]);
    await pumpEventQueue();
    expect(vm.canAdd, isTrue);
    service.list.add([for (var i = 0; i < 6; i++) _student(i)]);
    await pumpEventQueue();
    expect(vm.atLimit, isTrue);
    expect(await vm.add(kind: PreviewKind.student), isNull);
    expect(service.calls, ['watch admin1']);
  });

  test('adds once for a double tap, and says what went wrong', () async {
    service.list.add([]);
    await pumpEventQueue();
    service.hold = Completer();
    final first = vm.add(kind: PreviewKind.student, name: 'Lili', nameChinese: '丽丽', level: 'HSK 3');
    expect(vm.adding, isTrue);
    unawaited(vm.add(kind: PreviewKind.student));
    service.hold!.complete();
    expect(await first, isNull);
    expect(service.calls.skip(1), ['create student|Lili|丽丽|HSK 3']);
    expect(vm.adding, isFalse);

    service.fail = StateError('Too many');
    expect(await vm.add(kind: PreviewKind.teacher), 'Too many');
    expect(vm.adding, isFalse);
  });

  test('removes once for a double tap, and frees the card after an error', () async {
    service.hold = Completer();
    final first = vm.remove('s1');
    expect(vm.isRemoving('s1'), isTrue);
    expect(vm.isRemoving('s2'), isFalse);
    unawaited(vm.remove('s1'));
    service.fail = StateError('Not now');
    service.hold!.complete();
    expect(await first, 'Not now');
    expect(service.calls.skip(1), ['remove s1']);
    expect(vm.isRemoving('s1'), isFalse);
  });

  test('a chosen level stays on its card until it is saved', () async {
    final a = _student(1), b = _student(2, level: 'HSK 2');
    vm.setLevel(a, 'HSK 5');
    expect(vm.levelOf(a), 'HSK 5');
    expect(vm.levelOf(b), 'HSK 2');
  });

  test('an answer after the page closed changes nothing', () async {
    service.list.add([]);
    await pumpEventQueue();
    service.hold = Completer();
    final add = vm.add(kind: PreviewKind.teacher);
    vm.dispose();
    service.hold!.complete();
    expect(await add, isNull);
  });
}
