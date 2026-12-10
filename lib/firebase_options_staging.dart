import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

import 'firebase_options.dart';

/// Staging (owner 2026-12-10, option B in docs/STAGING.md): a second
/// Firebase project with its own database, so a change can be tried with
/// real sign-ins without touching the centre's data.
///
/// The values are the staging project's PUBLIC web config. They are not in
/// this file: `scripts/deploy_staging.sh` passes them with
/// `--dart-define-from-file=staging/firebase-web-config.json`. A normal
/// build has none of them, so it always uses the live project.
abstract final class StagingFirebase {
  static const projectId = String.fromEnvironment('FB_PROJECT_ID');

  /// True only in a staging build.
  static bool get isStaging =>
      projectId.isNotEmpty && projectId != DefaultFirebaseOptions.web.projectId;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: String.fromEnvironment('FB_API_KEY'),
    appId: String.fromEnvironment('FB_APP_ID'),
    messagingSenderId: String.fromEnvironment('FB_MESSAGING_SENDER_ID'),
    projectId: projectId,
    authDomain: String.fromEnvironment('FB_AUTH_DOMAIN'),
    storageBucket: String.fromEnvironment('FB_STORAGE_BUCKET'),
  );

  /// The options this build starts Firebase with.
  static FirebaseOptions get current =>
      isStaging ? web : DefaultFirebaseOptions.currentPlatform;
}
