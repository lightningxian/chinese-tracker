import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/build_flags.dart';
import '../core/session/active_firebase.dart';
import '../core/utils/level_utils.dart';
import '../models/app_user.dart';
import '../models/placement.dart';
import '../services/child_link_service.dart';
import '../services/teacher_link_code_service.dart';
import 'two_step_service.dart';

class AuthService extends ChangeNotifier {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    AppUser? previewUser,
    AppUser? knownUser,
    Future<void> Function()? leavePreview,
  })  : _auth = auth ?? ActiveFirebase.auth,
        _firestore = firestore ?? ActiveFirebase.firestore,
        _leavePreview = leavePreview,
        _knownUser = knownUser,
        _previewUser = previewUser;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// Preview (owner 2026-12-22): whom the preview shows, already read by the
  /// preview session. The Firebase user is then the preview account, while
  /// [appUser] is the student or teacher on screen. Null in the real app.
  final AppUser? _previewUser;
  final Future<void> Function()? _leavePreview;
  bool get isPreview => _previewUser != null;

  /// The admin's profile from before a preview (owner 2026-12-22): going back
  /// starts with it, so a weak connection cannot lose it.
  final AppUser? _knownUser;

  bool _disposed = false;

  /// A profile that arrives after a preview switched the app: nobody is
  /// left to tell.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  User? get firebaseUser => _auth.currentUser;
  AppUser? _appUser;
  AppUser? get appUser => _appUser;
  bool get isLoggedIn => isSignedIn && _appUser != null;

  /// A preview always counts as signed in: when its account is closed on the
  /// server, the preview session goes back to the admin, not to the sign-in
  /// page.
  bool get isSignedIn => isPreview || firebaseUser != null;

  /// True until the first [init] profile load finishes.
  /// Prevents cold-start redirects to `/complete-profile` while `appUser` is still null.
  bool _isInitializing = true;
  bool get isInitializing => _isInitializing;

  /// True while [signIn] already has a Firebase user but is still fetching
  /// the profile. The router stays put during this window instead of
  /// bouncing a valid account to `/complete-profile`.
  bool _profileLoading = false;
  bool get isProfileLoading => _profileLoading;

  /// Owner 2026-12-04: signed in with [AppConstants.defaultPassword] (or just
  /// registered with it) and no own password chosen yet. Kept per account on
  /// this device so a reload does not skip the Change password page; signing
  /// in with the default again on any device sets it again.
  bool _mustChangePassword = false;
  bool get mustChangePassword => _mustChangePassword;

  /// 2026-12-09 (review): the password typed at a sign-in that must be
  /// changed (the default, or a staff one-time password). Kept in memory
  /// only, for the re-check on the Choose your password page.
  String? _signInPassword;
  String get firstSignInPassword =>
      _signInPassword ?? AppConstants.defaultPassword;

  /// The one-time password of the last teacher or admin account this admin
  /// created; shown once, never stored.
  String? _lastCreatedPassword;
  String? get lastCreatedPassword => _lastCreatedPassword;

  static String _oneTimePassword() {
    const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(10, (_) => chars[r.nextInt(chars.length)]).join();
  }

  static String _mustChangeKey(String uid) => 'mustChangePassword_$uid';

  Future<void> _setMustChange(String uid, bool value) async {
    _mustChangePassword = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value) {
        await prefs.setBool(_mustChangeKey(uid), true);
      } else {
        await prefs.remove(_mustChangeKey(uid));
      }
    } catch (_) {
      // Storage refused (private mode): the flag still holds this session.
    }
  }

  Future<void> _loadMustChange(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _mustChangePassword = prefs.getBool(_mustChangeKey(uid)) ?? false;
    } catch (_) {
      _mustChangePassword = false;
    }
  }

  Future<void> init() async {
    if (isPreview) {
      // Nothing to read and nothing to check: no password to change, no
      // account to sign out.
      _appUser = _previewUser;
      _isInitializing = false;
      notifyListeners();
      return;
    }
    final user = firebaseUser;
    if (user != null && user.uid == _knownUser?.uid) {
      _appUser = _knownUser;
      _isInitializing = false;
      notifyListeners();
      try {
        await _loadAccount(user.uid);
      } catch (e) {
        debugPrint('Profile not refreshed: ${e.runtimeType}');
      }
      notifyListeners();
      return;
    }
    try {
      if (user != null) await _loadAccount(user.uid);
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _loadAccount(String uid) async {
    await _loadProfile(uid);
    await _loadMustChange(uid);
    if (_appUser?.active == false) {
      // Deactivated while signed in: drop the session on next launch.
      await _auth.signOut();
      _appUser = null;
    }
  }

  Future<void> refreshProfile() async {
    if (_previewUser case final shown?) {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(shown.uid)
          .get();
      // The level is not written back in its normal form, as below.
      if (doc.exists) _appUser = AppUser.fromFirestore(doc, role: shown.role);
      notifyListeners();
      return;
    }
    final user = firebaseUser;
    if (user == null) return;
    await _loadProfile(user.uid);
    notifyListeners();
  }

  Future<void> _loadProfile(String uid) async {
    final ref = _firestore.collection(AppConstants.usersCollection).doc(uid);
    var doc = await ref.get();
    if (!doc.exists && doc.metadata.isFromCache) {
      // Right after a cold start the SDK can answer from an empty cache
      // while the connection is still coming up; ask the server before
      // treating the profile as missing.
      doc = await ref.get(const GetOptions(source: Source.server));
    }
    // Signed out while this was loading.
    if (firebaseUser?.uid != uid) return;
    if (!doc.exists) {
      _appUser = null;
      return;
    }

    final data = doc.data() ?? {};
    final rawLevel = data['level'] as String?;
    final normalizedLevel = LevelUtils.normalizeHskLevel(rawLevel);
    if (rawLevel != null &&
        normalizedLevel != null &&
        rawLevel != normalizedLevel) {
      await doc.reference.update({'level': normalizedLevel});
      final refreshed = await doc.reference.get();
      _appUser = AppUser.fromFirestore(refreshed);
      return;
    }

    _appUser = AppUser.fromFirestore(doc);
  }

  /// Build 3: a self-registered student is `pending` until an admin
  /// approves them (level and teacher are set then). [linkCode] is optional;
  /// when typed it is still resolved BEFORE the auth account is created.
  Future<AppUser> register({
    required String nameIndonesian,
    required String email,
    required String password,
    required int termSize,
    required String linkCode,
    required RegistrationChoice choice,
    String? nameChinese,
    String? whatsapp,
    String? parentName,
    String? parentPhone,
  }) async {
    // Validate the link code BEFORE creating the auth account. Otherwise a bad
    // code leaves an orphaned Firebase Auth user with no Firestore profile,
    // and the email can no longer be re-registered.
    final teacherId = await _optionalTeacher(linkCode);

    // Owner 2026-12-10: the student typed their own password on the form.
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = credential.user!.uid;
    await _setMustChange(uid, false);
    final indonesian = nameIndonesian.trim();

    final profile = AppUser(
      uid: uid,
      email: email.trim(),
      name: indonesian,
      nameIndonesian: indonesian,
      nameChinese: _optional(nameChinese),
      whatsapp: _optional(whatsapp),
      parentName: _optional(parentName),
      parentPhone: _optional(parentPhone),
      role: AppConstants.roleStudent,
      teacherId: teacherId,
      termSize: termSize,
      createdAt: DateTime.now(),
      status: AppUser.statusPending,
      placementChoice: choice.toFields()['placementChoice'],
      placementTarget: choice.toFields()['placementTarget'],
      placementResultCode: choice.toFields()['placementResultCode'],
    );

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(profile.toMap());

    _appUser = profile;
    notifyListeners();
    return profile;
  }

  /// Registers a parent account, then links it to a child via that child's
  /// access code. The parent doc is created with no children; the linkChild
  /// Cloud Function performs the authoritative link server-side (clients cannot
  /// write studentIds/teacherIds).
  Future<AppUser> registerParent({
    required String nameIndonesian,
    required String email,
    required String childCode,
    required String password,
    String? nameChinese,
    String? whatsapp,
  }) async {
    // Validate the code first (fail fast, before creating an auth account).
    await ChildLinkService.resolveChild(rawCode: childCode);

    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = credential.user!.uid;
    await _setMustChange(uid, false);
    final indonesian = nameIndonesian.trim();

    // Create the parent profile with NO linked children — rules forbid clients
    // from writing studentIds/teacherIds. The linkChild function does the
    // authoritative link server-side after the account exists.
    final data = <String, dynamic>{
      'email': email.trim(),
      'name': indonesian,
      'nameIndonesian': indonesian,
      if (_optional(nameChinese) != null) 'nameChinese': _optional(nameChinese),
      if (_optional(whatsapp) != null) 'whatsapp': _optional(whatsapp),
      'role': AppConstants.roleParent,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(data);

    // Authoritative server-side link (writes studentIds/teacherIds via admin SDK).
    await ChildLinkService.linkChild(rawCode: childCode);

    await _loadProfile(uid);
    notifyListeners();
    return _appUser!;
  }

  /// Creates a Firebase Auth account without signing out the current admin.
  /// Owner 2026-12-10: every account (any role) starts with a random
  /// one-time password, shown once to the admin ([lastCreatedPassword]);
  /// the person chooses their own at the first sign-in
  /// (`mustChangePassword` on the profile).
  Future<AppUser> createUserByAdmin({
    required String nameIndonesian,
    required String email,
    required String role,
    String? nameChinese,
    String? whatsapp,
    String? parentName,
    String? parentPhone,
    String? level,
    int? termSize,
    List<String> studentIds = const [],
  }) async {
    if (_appUser?.isAdmin != true) {
      throw StateError('Only admins can create users from the admin panel.');
    }

    // For parent accounts, derive the linked teachers up front (needed so the
    // parent can read their children's class sessions).
    final isParentRole = role == AppConstants.roleParent;
    final teacherIds = isParentRole
        ? await _teacherIdsForStudents(studentIds)
        : const <String>[];

    final secondaryApp = await Firebase.initializeApp(
      name: 'AdminCreateUser_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      // 2026-12-04: the second app must use the emulator too, or an
      // emulator build creates the sign-in on the LIVE project.
      if (BuildFlags.useEmulators) {
        await secondaryAuth.useAuthEmulator('localhost', 9099);
      }
      // 2026-12-09 (review) for staff, owner 2026-12-10 for everyone: a
      // random one-time password instead of the public default.
      final password = _oneTimePassword();
      _lastCreatedPassword = password;
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user!.uid;
      await secondaryAuth.signOut();

      const ownerId = AppConstants.contentOwnerId;
      final isStudent = role == AppConstants.roleStudent;
      final indonesian = nameIndonesian.trim();
      final profile = AppUser(
        uid: uid,
        email: email.trim(),
        name: indonesian,
        nameIndonesian: indonesian,
        nameChinese: _optional(nameChinese),
        whatsapp: _optional(whatsapp),
        parentName: isStudent ? _optional(parentName) : null,
        parentPhone: isStudent ? _optional(parentPhone) : null,
        role: role,
        teacherId: isStudent && ownerId.isNotEmpty ? ownerId : null,
        level: isStudent ? level : null,
        termSize: isStudent ? termSize : null,
        studentIds: isParentRole ? studentIds : const [],
        createdAt: DateTime.now(),
      );

      final data = profile.toMap();
      if (isParentRole && teacherIds.isNotEmpty) {
        data['teacherIds'] = teacherIds;
      }
      data['mustChangePassword'] = true;

      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(uid)
          .set(data);

      return profile;
    } finally {
      await secondaryApp.delete();
    }
  }

  Future<List<String>> _teacherIdsForStudents(List<String> studentIds) async {
    final teacherIds = <String>{};
    for (final id in studentIds) {
      if (id.isEmpty) continue;
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(id)
          .get();
      final tid = doc.data()?['teacherId'] as String?;
      if (tid != null && tid.isNotEmpty) teacherIds.add(tid);
    }
    return teacherIds.toList();
  }

  /// Sends Firebase's password-reset email. Firebase does not reveal whether
  /// the address has an account, so callers should show a neutral message.
  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Owner 2026-11-23: any signed-in user changes their own password.
  /// Firebase wants a fresh sign-in first, so the current password is
  /// checked (reauthenticate), then the new one is set.
  /// Throws [FirebaseAuthException] (`wrong-password` /
  /// `invalid-credential`, `weak-password`, `too-many-requests`).
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    AskTwoStepCode? askCode,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    await TwoStepService.withCode(
        () => user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email, password: currentPassword)),
        askCode);
    await user.updatePassword(newPassword);
    if (newPassword != AppConstants.defaultPassword) {
      _signInPassword = null;
      await _setMustChange(user.uid, false);
      try {
        await _firestore
            .collection(AppConstants.usersCollection)
            .doc(user.uid)
            .update({'mustChangePassword': FieldValue.delete()});
      } catch (_) {
        // No flag on the profile (student or parent): nothing to clear.
      }
      notifyListeners();
    }
  }

  /// Owner 2026-11-24: confirms the password before deleting the account.
  Future<void> reauthenticate(String password, {AskTwoStepCode? askCode}) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    await TwoStepService.withCode(
        () => user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email, password: password)),
        askCode);
  }

  /// [askCode] asks an admin with two-step sign-in for the code.
  Future<AppUser> signIn({
    required String email,
    required String password,
    AskTwoStepCode? askCode,
  }) async {
    _profileLoading = true;
    try {
      final credential = await TwoStepService.withCode(
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
        askCode,
      );
      final uid = credential.user!.uid;
      await _loadProfile(uid);
      var mustChange = password == AppConstants.defaultPassword;
      if (!mustChange) {
        try {
          final doc = await _firestore
              .collection(AppConstants.usersCollection)
              .doc(uid)
              .get();
          mustChange = doc.data()?['mustChangePassword'] == true;
        } catch (_) {}
      }
      _signInPassword = mustChange ? password : null;
      await _setMustChange(uid, mustChange);
    } finally {
      _profileLoading = false;
    }
    if (_appUser?.active == false) {
      await _auth.signOut();
      _appUser = null;
      notifyListeners();
      throw FirebaseAuthException(
        code: 'user-disabled',
        message:
            'This account has been deactivated. Please contact the centre.',
      );
    }
    notifyListeners();
    if (_appUser == null) {
      throw FirebaseAuthException(
        code: 'profile-missing',
        message:
            'Your account exists, but profile data is missing. Please complete your profile.',
      );
    }
    return _appUser!;
  }

  Future<AppUser> completeProfile({
    required String nameIndonesian,
    required int termSize,
    required String linkCode,
    required RegistrationChoice choice,
    String? nameChinese,
    String? whatsapp,
    String? parentName,
    String? parentPhone,
  }) async {
    final user = firebaseUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'not-signed-in',
        message: 'Please sign in again.',
      );
    }

    // Owner 2026-12-22: this page also shows when the profile could not be
    // read. Saving must never replace one that exists (an admin would become
    // a pending student), so the server is asked first.
    final ref =
        _firestore.collection(AppConstants.usersCollection).doc(user.uid);
    final existing = await ref.get(const GetOptions(source: Source.server));
    if (existing.exists) {
      _appUser = AppUser.fromFirestore(existing);
      await _loadMustChange(user.uid);
      notifyListeners();
      return _appUser!;
    }

    final teacherId = await _optionalTeacher(linkCode);
    final indonesian = nameIndonesian.trim();

    final profile = AppUser(
      uid: user.uid,
      email: user.email ?? '',
      name: indonesian,
      nameIndonesian: indonesian,
      nameChinese: _optional(nameChinese),
      whatsapp: _optional(whatsapp),
      parentName: _optional(parentName),
      parentPhone: _optional(parentPhone),
      role: AppConstants.roleStudent,
      teacherId: teacherId,
      termSize: termSize,
      createdAt: DateTime.now(),
      status: AppUser.statusPending,
      placementChoice: choice.toFields()['placementChoice'],
      placementTarget: choice.toFields()['placementTarget'],
      placementResultCode: choice.toFields()['placementResultCode'],
    );

    await ref.set(profile.toMap());

    _appUser = profile;
    notifyListeners();
    return profile;
  }

  /// Build 3: the teacher link code is optional. Empty → no teacher (the
  /// admin picks one at approval); typed → resolved by `resolveLinkCode`.
  Future<String?> _optionalTeacher(String linkCode) async {
    if (linkCode.trim().isEmpty) return null;
    return TeacherLinkCodeService.resolveTeacherId(
      firestore: _firestore,
      rawCode: linkCode,
    );
  }

  String? _optional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  /// In a preview this is Back to admin.
  Future<void> signOut() async {
    if (isPreview) return _leavePreview?.call();
    await _auth.signOut();
    _appUser = null;
    _mustChangePassword = false;
    notifyListeners();
  }
}
