import '../core/utils/password_rules.dart';
import 'generated/app_localizations.dart';

/// The message for a [NewPasswordIssue]; null when there is none.
String? passwordIssueText(AppLocalizations l, NewPasswordIssue? issue) {
  return switch (issue) {
    null => null,
    NewPasswordIssue.tooShort => l.passwordTooShort,
    NewPasswordIssue.tooEasy => l.passwordTooEasy,
    NewPasswordIssue.reused => l.firstPasswordNotDefault,
    NewPasswordIssue.mismatch => l.passwordMismatch,
  };
}
