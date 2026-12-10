/// What is wrong with a password someone is choosing.
enum NewPasswordIssue { tooShort, tooEasy, reused, mismatch }

/// Owner 2026-12-10: every person chooses their own password (at sign-up,
/// or at the first sign-in of an account the admin made). One rule for the
/// sign-up form, the Choose your password page and the profile tab.
class PasswordRules {
  PasswordRules._();

  static const minLength = 8;

  /// Passwords anyone would try first, including the old shared starting
  /// password (2026-12-04 to 2026-12-10).
  static const _easy = {
    '123456789',
    '12345678',
    '1234567890',
    '87654321',
    '11111111',
    '00000000',
    '12341234',
    'password',
    'password1',
    'qwertyui',
    'qwerty123',
    'abcd1234',
    'katasandi',
    'easystudy',
  };

  /// The issue with [password] on its own (length, too easy, or one of
  /// [notAllowed], e.g. the one-time password it replaces).
  static NewPasswordIssue? issue(String password,
      {Iterable<String> notAllowed = const []}) {
    if (password.length < minLength) return NewPasswordIssue.tooShort;
    if (_easy.contains(password.toLowerCase())) return NewPasswordIssue.tooEasy;
    if (notAllowed.contains(password)) return NewPasswordIssue.reused;
    return null;
  }

  /// [issue], then the second box must match.
  static NewPasswordIssue? check(String password, String again,
      {Iterable<String> notAllowed = const []}) {
    return issue(password, notAllowed: notAllowed) ??
        (password == again ? null : NewPasswordIssue.mismatch);
  }
}
