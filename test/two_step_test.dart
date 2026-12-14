import 'package:chinese_tracker/services/two_step_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 2026-12-14: the code question at sign-in. Firebase itself is not
// here (its emulator has no authenticator codes), only our loop around it.
void main() {
  Future<String> send(String code) async {
    if (code == '123456') return 'in';
    throw FirebaseAuthException(code: 'invalid-verification-code');
  }

  test('a right code signs in, spaces or not', () async {
    expect(await TwoStepService.finish(askCode: (_) async => '123 456', send: send), 'in');
  });

  test('a wrong code asks again and says so', () async {
    final asked = <bool>[];
    final r = await TwoStepService.finish(
        askCode: (wrong) async {
          asked.add(wrong);
          return asked.length == 1 ? '000000' : '123456';
        },
        send: send);
    expect(r, 'in');
    expect(asked, [false, true]);
  });

  test('three wrong codes, or Cancel, stop the sign-in', () async {
    var n = 0;
    final cancelled = throwsA(isA<FirebaseAuthException>()
        .having((e) => e.code, 'code', 'two-step-cancelled'));
    await expectLater(
        TwoStepService.finish(
            askCode: (_) async {
              n++;
              return '000000';
            },
            send: send),
        cancelled);
    expect(n, 3);
    await expectLater(
        TwoStepService.finish(askCode: (_) async => null, send: send), cancelled);
  });

  test('other problems are not hidden', () async {
    await expectLater(
        TwoStepService.finish<String>(
            askCode: (_) async => '123456',
            send: (_) async => throw FirebaseAuthException(code: 'network-request-failed')),
        throwsA(isA<FirebaseAuthException>()
            .having((e) => e.code, 'code', 'network-request-failed')));
  });
}
