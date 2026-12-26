import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/class_term_widgets.dart';
import '../../core/widgets/profile_widgets.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../models/app_user.dart';
import '../../services/firestore_service.dart';
import '../../services/promotion_service.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/utils/load_errors.dart';

class AdminEditUserScreen extends StatefulWidget {
  const AdminEditUserScreen({
    super.key,
    required this.userId,
    this.embedded = false,
  });

  final String userId;
  final bool embedded;

  @override
  State<AdminEditUserScreen> createState() => _AdminEditUserScreenState();
}

class _AdminEditUserScreenState extends State<AdminEditUserScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameIndonesianController = TextEditingController();
  final _nameChineseController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _parentNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();

  AppUser? _user;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  /// Null for an old account without a level: nothing is chosen for them.
  String? _level;
  bool _levelPicked = false;

  /// Build 3: the levels a teacher teaches (Build 6 uses them).
  Set<String> _levels = {};
  int _termSize = AppConstants.defaultTermSize;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  @override
  void dispose() {
    _nameIndonesianController.dispose();
    _nameChineseController.dispose();
    _whatsappController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final user = await context.read<FirestoreService>().getUser(widget.userId);
    if (!mounted) return;

    if (user == null) {
      setState(() {
        _loading = false;
        _error = context.l10n.adminUserFormNotFound;
      });
      return;
    }

    _nameIndonesianController.text = user.displayNameIndonesian;
    _nameChineseController.text = user.nameChinese ?? '';
    _whatsappController.text = user.displayWhatsapp ?? '';
    _parentNameController.text = user.parentName ?? '';
    _parentPhoneController.text = user.parentPhone ?? '';
    setState(() {
      _user = user;
      _level = AppConstants.hskLevels.contains(user.level) ? user.level : null;
      _levels = user.levels.toSet();
      _termSize = user.termSize ?? AppConstants.defaultTermSize;
      _loading = false;
    });
    _startSig = _sig();
  }

  Future<void> _save() async {
    final user = _user;
    if (user == null || !_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final indonesian = _nameIndonesianController.text.trim();
      await context.read<FirestoreService>().updateUserProfile(
            userId: user.uid,
            name: indonesian,
            nameIndonesian: indonesian,
            nameChinese: _nameChineseController.text,
            whatsapp: _whatsappController.text,
            parentName: user.isStudent ? _parentNameController.text : null,
            parentPhone: user.isStudent ? _parentPhoneController.text : null,
            termSize: user.isStudent ? _termSize : null,
            levels: user.isTeacher
                ? [
                    for (final lv in AppConstants.hskLevels)
                      if (_levels.contains(lv)) lv,
                  ]
                : null,
          );
      // The level goes through the function, which keeps the history and
      // tells the student; only when the admin picked another one.
      final level = _level;
      if (user.isStudent &&
          _levelPicked &&
          level != null &&
          level != user.level &&
          !await _saveLevel(user.uid, level)) {
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(context.l10n.adminUserFormUpdated(indonesian))),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// The profile is saved by now. When the level is not, the page says so,
  /// keeps the choice for another try and goes on from what the server has.
  Future<bool> _saveLevel(String uid, String level) async {
    final firestore = context.read<FirestoreService>();
    try {
      if ((await PromotionService().setLevel([uid], level)).isEmpty) return true;
    } catch (e) {
      debugPrint('set level: $e');
    }
    AppUser? now;
    try {
      now = await firestore.getUser(uid);
    } catch (e) {
      debugPrint('read after set level: $e');
    }
    // Only the answer was lost: the level is there.
    if (now?.level == level) return true;
    if (!mounted) return false;
    setState(() {
      _user = now ?? _user;
      _level = _user?.level;
      _startSig = _sig();
      _level = level;
      _error = context.l10n.adminUserFormLevelFailed;
    });
    return false;
  }

  /// Owner 2026-11-24: what the editor held when it opened (or loaded).
  String? _startSig;
  String _sig() => [_nameIndonesianController.text, _nameChineseController.text, _whatsappController.text, _parentNameController.text, _parentPhoneController.text, _level, (_levels.toList()..sort()).join(','), '$_termSize'].join('|');
  bool get _dirty => _startSig != null && _sig() != _startSig;

  @override
  Widget build(BuildContext context) =>
      DiscardGuard(isDirty: () => !_saving && _dirty, child: _buildEditor(context));

  Widget _buildEditor(BuildContext context) {
    final user = _user;
    final l = context.l10n;

    return ShellNestedPage(
      embedded: widget.embedded,
      title: user == null
          ? l.adminUserFormEditTitle
          : l.adminUserFormEditRole(user.roleLocalized(l)),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : user == null
              ? Center(
                  child: Text(
                    _error ?? l.adminUserFormNotFound,
                    style: TextStyle(color: AppColors.error),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    ProfileHeaderCard(
                      user: user,
                      canEditPhoto: true,
                      onPhotoChanged: (url) {
                        setState(() {
                          _user = AppUser(
                            uid: user.uid,
                            email: user.email,
                            name: user.name,
                            role: user.role,
                            teacherId: user.teacherId,
                            level: user.level,
                            termSize: user.termSize,
                            nameIndonesian: user.nameIndonesian,
                            nameChinese: user.nameChinese,
                            whatsapp: user.whatsapp,
                            photoUrl: url,
                            parentName: user.parentName,
                            parentPhone: user.parentPhone,
                            phone: user.phone,
                            createdAt: user.createdAt,
                            active: user.active,
                          );
                        });
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: TextStyle(color: AppColors.error)),
                    ],
                    const SizedBox(height: 16),
                    AppCard(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l.adminUserFormProfileDetails,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                            ),
                            if (user.isStudent) ...[
                              const SizedBox(height: 4),
                              Text(
                                l.adminUserFormHskHint,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            ProfilePersonalFields(
                              nameIndonesianController:
                                  _nameIndonesianController,
                              nameChineseController: _nameChineseController,
                              whatsappController: _whatsappController,
                              email: user.email,
                              enabled: !_saving,
                              showParentFields: user.isStudent,
                              parentNameController: _parentNameController,
                              parentPhoneController: _parentPhoneController,
                            ),
                            if (user.isTeacher) ...[
                              const SizedBox(height: 16),
                              Text(
                                l.teacherLevelsTitle,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l.teacherLevelsHint,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final lv in AppConstants.hskLevels)
                                    FilterChip(
                                      label: Text(lv),
                                      selected: _levels.contains(lv),
                                      onSelected: _saving
                                          ? null
                                          : (on) => setState(() => on
                                              ? _levels.add(lv)
                                              : _levels.remove(lv)),
                                    ),
                                ],
                              ),
                            ],
                            if (user.isStudent) ...[
                              const SizedBox(height: 16),
                              ProfileStudentLearningFields(
                                level: _level,
                                termSize: _termSize,
                                enabled: !_saving,
                                onLevelChanged: (value) => setState(() {
                                  _level = value;
                                  _levelPicked = true;
                                }),
                                onTermSizeChanged: (value) =>
                                    setState(() => _termSize = value),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (user.isStudent) ...[
                      const SizedBox(height: 16),
                      // Same term editor the teacher has on the student page,
                      // so admins can add terms and change deadlines too.
                      StudentClassTermSection(
                        studentId: user.uid,
                        showAddButton: true,
                        allowManage: true,
                      ),
                    ],
                    const SizedBox(height: 16),
                    ProfileAccountMeta(user: user),
                    const SizedBox(height: 24),
                    ProfileSaveButton(saving: _saving, onPressed: _save),
                  ],
                ),
    );
  }
}
