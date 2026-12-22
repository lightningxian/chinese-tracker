import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Preview (owner 2026-12-22): the Firebase the pages on screen talk to.
/// Normally the app's own; while an admin has a preview open it is a second
/// app with its own sign-in, so nothing in the preview can use the admin's
/// rights.
///
/// Every page and service reads Firebase from here, never through
/// `FirebaseX.instance` (test/active_firebase_source_test.dart). A service
/// takes its instances in its constructor: work that finishes after the
/// preview closed then still runs as the preview account.
abstract final class ActiveFirebase {
  /// Null = the app's own Firebase.
  static FirebaseApp? _preview;

  /// True while a preview is on screen.
  static bool get isPreview => _preview != null;

  /// Only the preview session switches this, while no page is mounted: the
  /// second app to enter a preview, null to go back.
  static void use(FirebaseApp? previewApp) => _preview = previewApp;

  // Looked up at each read: nothing touches Firebase before start-up ends.
  static FirebaseAuth get auth => switch (_preview) {
        null => FirebaseAuth.instance,
        final app => FirebaseAuth.instanceFor(app: app),
      };

  static FirebaseFirestore get firestore => switch (_preview) {
        null => FirebaseFirestore.instance,
        final app => FirebaseFirestore.instanceFor(app: app),
      };

  static FirebaseFunctions get functions => switch (_preview) {
        null => FirebaseFunctions.instance,
        final app => FirebaseFunctions.instanceFor(app: app),
      };

  static FirebaseStorage get storage => switch (_preview) {
        null => FirebaseStorage.instance,
        final app => FirebaseStorage.instanceFor(app: app),
      };
}

/// The server said no because this is only a preview (owner 2026-12-22):
/// a function answers with the reason, the database rules only with a code.
bool refusedInPreview(Object error) {
  if (error is! FirebaseException) return false;
  if (error is FirebaseFunctionsException) {
    final details = error.details;
    if (details is Map && details['reason'] == 'preview') return true;
  }
  return ActiveFirebase.isPreview &&
      (error.code == 'permission-denied' || error.code == 'unauthorized');
}
