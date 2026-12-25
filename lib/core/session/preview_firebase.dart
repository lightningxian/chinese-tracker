import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../models/app_user.dart';
import '../../services/preview_service.dart';
import '../constants/app_constants.dart';
import '../constants/build_flags.dart';
import '../utils/emulator_guard.dart';
import '../utils/emulators.dart';
import 'preview_session.dart';

/// Preview (owner 2026-12-22): the second Firebase app with its own sign-in.
/// The admin stays signed in on the app's own. Tests give a fake.
class PreviewFirebase {
  static const _name = 'preview';

  FirebaseApp? _app;

  /// The admin signed in on the app's own Firebase.
  String? get adminUid => FirebaseAuth.instance.currentUser?.uid;

  /// The same, at every sign-in and sign-out; browser tabs share it.
  Stream<String?> get adminUidChanges =>
      FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);

  /// Made once and never deleted: the plugins keep their instances by the
  /// app's name, so a second one of that name would get the dead ones.
  Future<FirebaseApp> _ready() async {
    if (_app case final app?) return app;
    final app = Firebase.apps.where((a) => a.name == _name).firstOrNull ??
        await Firebase.initializeApp(
            name: _name, options: Firebase.app().options);
    // What a preview read must not stay on the admin's device.
    FirebaseFirestore.instanceFor(app: app).settings =
        const Settings(persistenceEnabled: false);
    if (BuildFlags.useEmulators) {
      await connectToEmulators(app);
      if (!authEmulatorAttached(_name)) {
        throw StateError('The preview is not attached to the local emulator, '
            'so it did not start (it would sign in to the LIVE project).');
      }
    }
    return _app = app;
  }

  /// Signs in to the preview account and reads the person to show: a refused
  /// read is found here, while the admin's page is still on screen.
  Future<({FirebaseApp app, AppUser user})> signIn(PreviewStart start) async {
    final app = await _ready();
    final auth = FirebaseAuth.instanceFor(app: app);
    // Android keeps the last sign-in when the app is killed.
    await auth.signOut();
    // Web: gone with the tab, so a reload is the admin's own app again.
    // (Android has no such switch; there the app always starts as the admin.)
    if (kIsWeb) await auth.setPersistence(Persistence.NONE);
    await auth.signInWithEmailAndPassword(
        email: start.email, password: start.password);
    final doc =
        await _user(app, start.viewUid.isEmpty ? start.id : start.viewUid)
            .get(const GetOptions(source: Source.server));
    if (!doc.exists) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'not-found');
    }
    return (app: app, user: AppUser.fromFirestore(doc, role: start.kind.role));
  }

  /// Says when the preview is over for another reason than Back to admin.
  Stream<PreviewEnd> watchEnd(PreviewStart start) => _user(_app!, start.id)
      .snapshots()
      .where((doc) => !doc.metadata.isFromCache)
      .map((doc) => previewEndOf(doc.data(), start))
      .where((end) => end != null)
      .cast<PreviewEnd>();

  Future<void> signOut() async {
    if (_app case final app?) {
      await FirebaseAuth.instanceFor(app: app).signOut();
    }
  }

  /// Signs out a preview that was open when the app was killed (Android keeps
  /// its sign-in). Only the second app: the admin's own sign-in stays.
  Future<void> signOutLeftover() async {
    await FirebaseAuth.instanceFor(app: await _ready()).signOut();
  }

  DocumentReference<Map<String, dynamic>> _user(FirebaseApp app, String id) =>
      FirebaseFirestore.instanceFor(app: app)
          .collection(AppConstants.usersCollection)
          .doc(id);
}

/// What the preview account's document says about the preview [start]ed here;
/// null = still open. [data] is null when the account was removed.
PreviewEnd? previewEndOf(Map<String, dynamic>? data, PreviewStart start) {
  if (data == null) return PreviewEnd.ended;
  if (data['previewSession'] != start.session) {
    return PreviewEnd.openedElsewhere;
  }
  // Closing writes "now" over the time given at the start.
  final until = (data['previewUntil'] as Timestamp?)?.toDate();
  final closed = until == null ||
      until.isBefore(start.expiresAt.subtract(const Duration(minutes: 1)));
  return closed ? PreviewEnd.ended : null;
}
