import 'package:firebase_auth/firebase_auth.dart';

import '../core/session/active_firebase.dart';

/// Asks the person for the 6-digit code of their authenticator app.
/// [wrong] = the last code was refused. Null = they gave up.
typedef AskTwoStepCode = Future<String?> Function(bool wrong);

/// Review 2026-12-14: two-step sign-in for admins (password + a code from an
/// authenticator app). The card shows only in builds with
/// `--dart-define=TWO_STEP=true`, after the Firebase project is prepared
/// (docs/OWNER_PROCEDURES.md, part H); signing in with a code always works.
class TwoStepService {
  TwoStepService({FirebaseAuth? auth}) : _auth = auth ?? ActiveFirebase.auth;

  final FirebaseAuth _auth;

  static const enabled = bool.fromEnvironment('TWO_STEP');
  static const _tries = 3;

  /// Runs a sign-in. When the account has a second step, asks for the code
  /// (three tries) and finishes the sign-in with it.
  static Future<UserCredential> withCode(
    Future<UserCredential> Function() signIn,
    AskTwoStepCode? askCode,
  ) async {
    try {
      return await signIn();
    } on FirebaseAuthMultiFactorException catch (e) {
      if (askCode == null) rethrow;
      final hint = e.resolver.hints.whereType<TotpMultiFactorInfo>().firstOrNull ??
          e.resolver.hints.firstOrNull;
      if (hint == null) rethrow;
      return finish<UserCredential>(
        askCode: askCode,
        send: (code) async => e.resolver.resolveSignIn(
            await TotpMultiFactorGenerator.getAssertionForSignIn(hint.uid, code)),
      );
    }
  }

  /// Asks for a code and sends it until it is right, [_tries] times at most.
  static Future<T> finish<T>({
    required AskTwoStepCode askCode,
    required Future<T> Function(String code) send,
  }) async {
    var wrong = false;
    for (var i = 0; i < _tries; i++) {
      final code = (await askCode(wrong))?.replaceAll(RegExp(r'\D'), '');
      if (code == null) break;
      try {
        return await send(code);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'invalid-verification-code') rethrow;
        wrong = true;
      }
    }
    throw FirebaseAuthException(code: 'two-step-cancelled');
  }

  bool get emailVerified => _auth.currentUser?.emailVerified ?? false;

  Future<void> sendEmailCheck() async => _auth.currentUser?.sendEmailVerification();

  /// The account's second step, or null when it has none.
  Future<MultiFactorInfo?> current() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    await user.reload();
    return (await _auth.currentUser!.multiFactor.getEnrolledFactors()).firstOrNull;
  }

  Future<TotpSecret> begin() async => TotpMultiFactorGenerator.generateSecret(
      await _auth.currentUser!.multiFactor.getSession());

  Future<String> qrUrl(TotpSecret secret) async => secret.generateQrCodeUrl(
        accountName: _auth.currentUser?.email ?? 'admin',
        issuer: 'Easy Study',
      );

  Future<void> turnOn(TotpSecret secret, String code) async =>
      _auth.currentUser!.multiFactor.enroll(
        await TotpMultiFactorGenerator.getAssertionForEnrollment(
            secret, code.replaceAll(RegExp(r'\D'), '')),
        displayName: 'Authenticator',
      );

  Future<void> turnOff(MultiFactorInfo factor) =>
      _auth.currentUser!.multiFactor.unenroll(multiFactorInfo: factor);
}
