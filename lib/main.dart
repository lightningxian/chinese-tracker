import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/constants/build_flags.dart';
import 'core/constants/test_accounts.dart';
import 'core/utils/launch_params.dart';
import 'core/utils/emulator_guard.dart';
import 'services/error_reporter.dart';
import 'firebase_options_staging.dart';

/// `flutter run --dart-define=USE_EMULATORS=true` points the app at the local
/// Firebase Emulator Suite (ports from firebase.json) instead of the live
/// project. Seed it with `python3 scripts/seed_emulator.py`.
Future<void> _connectToEmulators() async {
  const host = 'localhost';
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
  await FirebaseStorage.instance.useStorageEmulator(host, 9199);
  debugPrint('Connected to Firebase emulators on $host');
}

/// Firebase App Check: proves requests come from this app. Web uses
/// reCAPTCHA Enterprise (score-based "Website" key from Google Cloud
/// console → Security → reCAPTCHA, passed as
/// `--dart-define=APP_CHECK_SITE_KEY`; the console no longer offers v3 keys,
/// 2026-11-16), or the debug provider on local runs
/// (`APP_CHECK_DEBUG=true`); Android uses Play
/// Integrity in release builds and the debug provider in debug builds.
/// Skipped until the owner has set a site key, so the app keeps working
/// before the console setup. Firebase AI Logic (worksheet import) requires
/// App Check; Firestore, Functions and Storage are left unenforced in the
/// console because the Android APK is sideloaded (no Play Integrity verdict).
/// A failure here must never block startup.
Future<void> _activateAppCheck() async {
  final configured =
      BuildFlags.appCheckSiteKey.isNotEmpty || BuildFlags.appCheckDebug;
  if (!configured) return;
  try {
    await FirebaseAppCheck.instance.activate(
      providerWeb: BuildFlags.appCheckDebug
          ? WebDebugProvider()
          : ReCaptchaEnterpriseProvider(BuildFlags.appCheckSiteKey),
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
    );
  } catch (e) {
    debugPrint('App Check could not start: $e');
  }
}

Future<void> _loadReadingFont() async {
  try {
    await (FontLoader('Noto Sans SC Reading')
          ..addFont(rootBundle.load('assets/fonts/NotoSansSC-Reading.ttf')))
        .load();
  } catch (e) {
    debugPrint('reading font: $e');
  }
}

Future<void> main() async {
  await runZonedGuarded(() async {
    // Clean web addresses (/login, not /#/login). Hosting rewrites every
    // path to index.html, so deep links and refreshes resolve. No-op off web.
    usePathUrlStrategy();
    LaunchParams.capture(Uri.base);
    WidgetsFlutterBinding.ensureInitialized();
    // UX review 2026-12-09: on the web, Flutter builds its accessibility
    // tree only after a screen reader presses a hidden button, so screen
    // readers and browser tools saw an empty page. Keep it always on.
    if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
    // Build 10: on the web the Chinese reading font is not in the font list
    // (tool/web_postbuild.mjs), because the engine waits for every listed
    // font before the first frame. It loads here, next to the Firebase
    // start; text drawn before it arrives is redrawn when it does.
    // The sign-in pages need little Chinese: there the 1.3 MB wait until
    // the first picture is on the screen (review 2026-12-14).
    final signInPage =
        const {'/login', '/register'}.contains(Uri.base.path);
    if (kIsWeb && !signInPage) unawaited(_loadReadingFont());

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      // Owner 2026-12-01: keep a record the admin can read (App errors).
      ErrorReporter.report(details.exception, details.stack,
          where: details.context?.toString() ?? details.library ?? '');
      // Emulator bundles are release builds; print there too so a broken
      // screen shows its reason in the browser console (never on live).
      if (kDebugMode || BuildFlags.useEmulators) {
        debugPrint('FlutterError: ${details.exceptionAsString()}\n'
            '${details.context ?? ''}\n${details.stack ?? ''}');
      }
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      ErrorReporter.report(error, stack, where: 'async');
      if (kDebugMode) {
        debugPrint('Uncaught async error: $error\n$stack');
      }
      return true;
    };

    // The PDF engine starts on first use (core/utils/pdf_engine.dart).
    // Month and weekday names for Indonesian dates (LocaleController sets
    // Intl.defaultLocale); English is built in.
    await initializeDateFormatting('id');
    // Live project, or the staging project in a staging build
    // (docs/STAGING.md).
    await Firebase.initializeApp(
      options: StagingFirebase.current,
    );
    await _activateAppCheck();
    if (BuildFlags.useEmulators) {
      await _connectToEmulators();
      if (!authEmulatorAttached()) {
        // Auth started before the emulator could be attached (a reload with
        // a signed-in user): it would talk to the LIVE project. Drop the
        // local session (no network) and reload once; if that does not
        // help, refuse to start rather than sign anyone in to live.
        await FirebaseAuth.instance.signOut();
        if (takeEmulatorRetry()) {
          reloadPage();
          return;
        }
        runApp(const _EmulatorNotAttachedApp());
        return;
      }
      resetEmulatorRetry();
      // Build 8: the screenshot runner (tool/screenshots/run.mjs) signs in
      // with ?as=<email> and the emulator-only password. Emulator builds
      // only: this branch is compiled out of the live bundle.
      final as = Uri.base.queryParameters['as'];
      if (as != null && as.contains('@')) {
        try {
          await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: as, password: TestAccounts.password);
        } catch (e) {
          debugPrint('Screenshot sign-in failed: $e');
        }
      }
    }
    runApp(const ChineseTrackerApp());
    if (kIsWeb && signInPage) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => unawaited(_loadReadingFont()));
    }
  }, (error, stack) {
    ErrorReporter.report(error, stack, where: 'zone');
    if (kDebugMode) {
      debugPrint('Zone error: $error\n$stack');
    }
  });
}

/// Emulator build whose Auth could not be attached to the local emulator:
/// nothing starts, so nobody can sign in to the live project by accident.
class _EmulatorNotAttachedApp extends StatelessWidget {
  const _EmulatorNotAttachedApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'EMULATOR build: Firebase Auth is not attached to the local '
              'emulator, so the app did not start (it would sign in to the '
              'LIVE project). Close this tab and open the app in a new one.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
