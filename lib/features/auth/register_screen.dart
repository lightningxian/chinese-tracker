import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/auth_scaffold.dart';
import '../../core/utils/password_rules.dart';
import '../../core/widgets/language_toggle.dart';
import '../../core/widgets/placement_choice_fields.dart';
import '../../core/widgets/registration_identity_fields.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_password.dart';
import '../../services/auth_service.dart';
import '../../services/child_link_service.dart';
import '../../models/app_user.dart';
import '../../models/placement.dart';
import '../../models/teacher_link_code.dart';
import '../../core/utils/load_errors.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.initialResultCode});

  /// Build 3: `/register?placement=CODE` from a visitor's result page.
  final String? initialResultCode;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameIndonesianController = TextEditingController();
  final _nameChineseController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _parentNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _linkCodeController = TextEditingController();
  final _childCodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordAgainController = TextEditingController();
  bool _showPassword = false;

  String _role = AppConstants.roleStudent;
  bool _loading = false;
  String? _error;
  int _termSize = AppConstants.defaultTermSize;
  late RegistrationChoice _choice = RegistrationChoice(
    choice: (widget.initialResultCode ?? '').isNotEmpty
        ? AppUser.choiceTest
        : AppUser.choiceHsk1,
    resultCode: widget.initialResultCode ?? '',
  );

  bool get _isParent => _role == AppConstants.roleParent;
  bool get _isStudent => _role == AppConstants.roleStudent;

  @override
  void dispose() {
    _nameIndonesianController.dispose();
    _nameChineseController.dispose();
    _whatsappController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _emailController.dispose();
    _linkCodeController.dispose();
    _childCodeController.dispose();
    _passwordController.dispose();
    _passwordAgainController.dispose();
    super.dispose();
  }

  /// The message for a start-level choice that cannot be sent yet.
  String? _choiceMessage() {
    final l = context.l10n;
    return switch (_choice.issue) {
      null => null,
      RegistrationChoiceIssue.targetMissing => l.registerTargetLevelRequired,
      RegistrationChoiceIssue.resultCodeInvalid => l.placementErrBadResultCode,
      RegistrationChoiceIssue.resultCodeUnchecked => l.registerResultCodeCheckFirst,
      RegistrationChoiceIssue.resultCodeClaimed => l.placementErrClaimed,
    };
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isStudent) {
      final msg = _choiceMessage();
      if (msg != null) {
        setState(() => _error = msg);
        return;
      }
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    final auth = context.read<AuthService>();
    try {
      if (_isParent) {
        await auth.registerParent(
          nameIndonesian: _nameIndonesianController.text,
          nameChinese: _nameChineseController.text,
          whatsapp: _whatsappController.text,
          email: _emailController.text,
          childCode: _childCodeController.text,
          password: _passwordController.text,
        );
      } else {
        await auth.register(
          nameIndonesian: _nameIndonesianController.text,
          nameChinese: _nameChineseController.text,
          whatsapp: _whatsappController.text,
          parentName: _parentNameController.text,
          parentPhone: _parentPhoneController.text,
          email: _emailController.text,
          password: _passwordController.text,
          termSize: _termSize,
          linkCode: _linkCodeController.text,
          choice: _choice,
        );
        if (!mounted) return;
        // Registration notifications for admin + teacher are created
        // server-side by the onUserCreated Cloud Function (students aren't
        // allowed to write notifications), so nothing to do here.
      }
    } on TeacherLinkCodeException catch (e) {
      setState(() => _error = e.message);
    } on ChildLinkException catch (e) {
      setState(() => _error = e.message);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _authErrorMessage(e));
    } on FirebaseException catch (e) {
      setState(() => _error = _firebaseErrorMessage(e));
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _authErrorMessage(FirebaseAuthException e) {
    final l = context.l10n;
    switch (e.code) {
      case 'email-already-in-use':
        return l.registerErrorEmailInUse;
      case 'weak-password':
        return l.registerErrorWeakPassword;
      case 'invalid-email':
        return l.registerErrorInvalidEmail;
      case 'operation-not-allowed':
        return l.registerErrorOperationNotAllowed;
      default:
        return e.message ?? l.registerErrorGeneric(e.code);
    }
  }

  String _firebaseErrorMessage(FirebaseException e) {
    final l = context.l10n;
    if (e.code == 'permission-denied') {
      return l.registerErrorPermissionDenied;
    }
    return e.message ?? l.registerErrorFirebase(e.code);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AuthScaffold(
      title: l.registerTitle,
      subtitle: l.registerSubtitle,
      showBackButton: true,
      // Opened by a direct link there is nothing to pop; go home instead.
      onBack: () => context.canPop() ? context.pop() : context.go('/'),
      topAction: const LanguageToggle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: AppConstants.roleStudent,
                label: Text(l.commonStudent),
              ),
              ButtonSegment(
                value: AppConstants.roleParent,
                label: Text(l.commonParent),
              ),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() => _role = s.first),
          ),
          const SizedBox(height: 24),
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _error!,
                style: TextStyle(color: AppColors.error),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Form(
            key: _formKey,
            child: Column(
              children: [
                // Owner 2026-12-04: the email first.
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: l.commonEmail,
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                  validator: (v) => v == null || !v.contains('@')
                      ? l.registerEmailInvalid
                      : null,
                ),
                const SizedBox(height: 16),
                RegistrationIdentityFields(
                  nameIndonesianController: _nameIndonesianController,
                  nameChineseController: _nameChineseController,
                  whatsappController: _whatsappController,
                  enabled: !_loading,
                  // Owner 2026-12-04: only the Indonesian name and the phone
                  // are required; older students register without a parent.
                  requireChineseName: false,
                  requireWhatsapp: true,
                  showParentFields: _isStudent,
                  requireParentFields: false,
                  showChineseName: _isStudent,
                  parentNameController: _parentNameController,
                  parentPhoneController: _parentPhoneController,
                ),
                const SizedBox(height: 16),
                // Owner 2026-12-10: the person chooses their own password
                // here (the shared starting password is gone).
                AutofillGroup(
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _passwordController,
                        obscureText: !_showPassword,
                        enabled: !_loading,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: l.commonPassword,
                          prefixIcon: const Icon(Icons.lock_outline),
                          helperText: l.registerPasswordHelper,
                          helperMaxLines: 2,
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? l.a11yHidePassword
                                : l.a11yShowPassword,
                            icon: Icon(_showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                            onPressed: () => setState(
                                () => _showPassword = !_showPassword),
                          ),
                        ),
                        validator: (v) =>
                            passwordIssueText(l, PasswordRules.issue(v ?? '')),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordAgainController,
                        obscureText: !_showPassword,
                        enabled: !_loading,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: l.registerPasswordAgain,
                          prefixIcon: const Icon(Icons.lock_outline),
                        ),
                        validator: (v) => v == _passwordController.text
                            ? null
                            : passwordIssueText(
                                l, NewPasswordIssue.mismatch),
                      ),
                    ],
                  ),
                ),
                if (_isParent) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _childCodeController,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: l.registerChildCodeLabel,
                      hintText: l.commonCodeHint,
                      prefixIcon: const Icon(Icons.family_restroom_outlined),
                      helperText: l.registerChildCodeHelper,
                    ),
                    validator: (v) => v == null || v.trim().length < 4
                        ? l.registerChildCodeRequired
                        : null,
                  ),
                ],
                if (_isStudent) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _linkCodeController,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: l.teacherLinkCodeOptionalLabel,
                      hintText: l.commonCodeHint,
                      prefixIcon: const Icon(Icons.link_outlined),
                      helperText: l.teacherLinkCodeOptionalHelper,
                      helperMaxLines: 3,
                    ),
                    // Optional (Build 3): the admin sets the teacher when
                    // approving. A typed code must still look like one.
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      return t.isNotEmpty && t.length < 4
                          ? l.teacherLinkCodeRequired
                          : null;
                    },
                  ),
                  const SizedBox(height: 20),
                  PlacementChoiceFields(
                    value: _choice,
                    enabled: !_loading,
                    onChanged: (v) => setState(() {
                      _choice = v;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: _termSize,
                    decoration: InputDecoration(
                      labelText: l.commonLessonsPerTerm,
                      prefixIcon: const Icon(Icons.calendar_view_week_outlined),
                    ),
                    items: AppConstants.termSizes
                        .map(
                          (size) => DropdownMenuItem(
                            value: size,
                            child: Text(l.commonLessonsPerTermOption(size)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _termSize = v ?? _termSize),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.navy,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: _loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _isParent ? l.registerSubmitParent : l.registerTitle,
                  ),
          ),
        ],
      ),
    );
  }
}
