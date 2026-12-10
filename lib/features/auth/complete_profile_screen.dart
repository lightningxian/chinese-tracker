import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/placement_choice_fields.dart';
import '../../core/widgets/registration_identity_fields.dart';
import '../../l10n/l10n.dart';
import '../../models/placement.dart';
import '../../models/teacher_link_code.dart';
import '../../services/auth_service.dart';
import '../../core/utils/load_errors.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameIndonesianController = TextEditingController();
  final _nameChineseController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _parentNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();
  final _linkCodeController = TextEditingController();

  RegistrationChoice _choice = const RegistrationChoice();
  int _termSize = AppConstants.defaultTermSize;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameIndonesianController.dispose();
    _nameChineseController.dispose();
    _whatsappController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _linkCodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l = context.l10n;
    final issue = switch (_choice.issue) {
      null => null,
      RegistrationChoiceIssue.targetMissing => l.registerTargetLevelRequired,
      RegistrationChoiceIssue.resultCodeInvalid => l.placementErrBadResultCode,
      RegistrationChoiceIssue.resultCodeUnchecked => l.registerResultCodeCheckFirst,
      RegistrationChoiceIssue.resultCodeClaimed => l.placementErrClaimed,
    };
    if (issue != null) {
      setState(() => _error = issue);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final auth = context.read<AuthService>();
      // Teacher accounts are created by admins; this screen is students only.
      await auth.completeProfile(
        nameIndonesian: _nameIndonesianController.text,
        nameChinese: _nameChineseController.text,
        whatsapp: _whatsappController.text,
        parentName: _parentNameController.text,
        parentPhone: _parentPhoneController.text,
        termSize: _termSize,
        linkCode: _linkCodeController.text,
        choice: _choice,
      );
    } on TeacherLinkCodeException catch (e) {
      setState(() => _error = e.message);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? l.completeProfileFailed);
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<AuthService>().firebaseUser?.email ?? '';
    final l = context.l10n;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(l.completeProfileTitle),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            await context.read<AuthService>().signOut();
            if (context.mounted) context.go('/login');
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: AppLogo(height: 64)),
                const SizedBox(height: 20),
                Text(
                  l.completeProfileTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  l.completeProfileMissing,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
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
                      RegistrationIdentityFields(
                        nameIndonesianController: _nameIndonesianController,
                        nameChineseController: _nameChineseController,
                        whatsappController: _whatsappController,
                        enabled: !_loading,
                        // Owner 2026-12-04: name and phone only.
                        requireChineseName: false,
                        requireWhatsapp: true,
                        showParentFields: true,
                        requireParentFields: false,
                        parentNameController: _parentNameController,
                        parentPhoneController: _parentPhoneController,
                      ),
                      ...[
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
                            prefixIcon:
                                const Icon(Icons.calendar_view_week_outlined),
                          ),
                          items: AppConstants.termSizes
                              .map((size) => DropdownMenuItem(
                                    value: size,
                                    child: Text(
                                        l.commonLessonsPerTermOption(size)),
                                  ))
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
                      : Text(l.completeProfileSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
