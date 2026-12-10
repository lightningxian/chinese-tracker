import 'package:chinese_tracker/core/utils/password_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PasswordRules', () {
    test('needs at least 8 characters', () {
      expect(PasswordRules.issue('abc123'), NewPasswordIssue.tooShort);
      expect(PasswordRules.issue('Bambu-17'), isNull);
    });

    test('refuses the old shared starting password and other easy ones', () {
      expect(PasswordRules.issue('123456789'), NewPasswordIssue.tooEasy);
      expect(PasswordRules.issue('PASSWORD'), NewPasswordIssue.tooEasy);
      expect(PasswordRules.issue('12345678'), NewPasswordIssue.tooEasy);
    });

    test('refuses the one-time password it replaces', () {
      expect(
          PasswordRules.issue('Xk7pQ2mNa9', notAllowed: ['Xk7pQ2mNa9']),
          NewPasswordIssue.reused);
    });

    test('the second box must match', () {
      expect(PasswordRules.check('Bambu-17', 'Bambu-18'),
          NewPasswordIssue.mismatch);
      expect(PasswordRules.check('Bambu-17', 'Bambu-17'), isNull);
      // A short password is reported before a mismatch.
      expect(PasswordRules.check('abc', 'abcd'), NewPasswordIssue.tooShort);
    });
  });
}
