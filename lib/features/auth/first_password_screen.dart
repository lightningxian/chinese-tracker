import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/auth_scaffold.dart';
import '../../core/widgets/language_toggle.dart';
import '../../l10n/l10n.dart';
import '../../services/auth_service.dart';
import '../../services/saved_accounts_service.dart';

/// Owner 2026-12-04: after signing in with the default password (every new
/// account starts with it) the person chooses their own before anything
/// else. The router sends them here while [AuthService.mustChangePassword].
class FirstPasswordScreen extends StatefulWidget {
  const FirstPasswordScreen({super.key});

  @override
  State<FirstPasswordScreen> createState() => _FirstPasswordScreenState();
}

class _FirstPasswordScreenState extends State<FirstPasswordScreen> {
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = context.l10n;
    final next = _next.text;
    if (next.length < 8) {
      setState(() => _error = l.passwordTooShort);
      return;
    }
    if (next == AppConstants.defaultPassword ||
        next == context.read<AuthService>().firstSignInPassword) {
      setState(() => _error = l.firstPasswordNotDefault);
      return;
    }
    if (next != _again.text) {
      setState(() => _error = l.passwordMismatch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    final saved = context.read<SavedAccountsService>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final email = auth.firebaseUser?.email ?? '';
      await auth.changePassword(
        currentPassword: auth.firstSignInPassword,
        newPassword: next,
      );
      if (email.isNotEmpty) await saved.updateStoredPassword(email, next);
      messenger.showSnackBar(SnackBar(content: Text(l.passwordChanged)));
      // The router leaves this page once the flag is cleared.
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = switch (e.code) {
            // Changed elsewhere already (e.g. on another device): sign in
            // again with the password they chose.
            'wrong-password' ||
            'invalid-credential' ||
            'invalid-login-credentials' =>
              l.firstPasswordAlreadyChanged,
            'weak-password' => l.passwordTooShort,
            'too-many-requests' => l.passwordTooManyTries,
            _ => e.message ?? e.code,
          });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _show ? context.l10n.a11yHidePassword : context.l10n.a11yShowPassword,
            icon: Icon(_show
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            onPressed: () => setState(() => _show = !_show),
          ),
        );
    return PopScope(
      canPop: false,
      child: AuthScaffold(
        title: l.firstPasswordTitle,
        subtitle: l.firstPasswordSubtitle,
        topAction: const LanguageToggle(),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _next,
                obscureText: !_show,
                autofocus: true,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                decoration: deco(l.passwordNew),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _again,
                obscureText: !_show,
                autofillHints: const [AutofillHints.newPassword],
                decoration: deco(l.passwordNewAgain),
                onSubmitted: (_) => _busy ? null : _submit(),
              ),
              const SizedBox(height: 8),
              Text(
                l.passwordRule,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: AppColors.error)),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l.firstPasswordSave),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => context.read<AuthService>().signOut(),
                child: Text(l.firstPasswordSignOut),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
