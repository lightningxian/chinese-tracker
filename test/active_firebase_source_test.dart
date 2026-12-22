import 'dart:io';

import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-22: while an admin looks at a preview, the admin is still
/// signed in on the app's own Firebase. Code that reads `FirebaseX.instance`
/// inside a preview would act with the admin's rights, so only the files
/// below may do it.
const _allowed = {
  // The holder itself.
  'lib/core/session/active_firebase.dart',
  // Start-up: emulators, App Check, the first sign-in.
  'lib/main.dart',
  'lib/core/utils/emulators.dart',
  // The preview's own sign-in, and a look at who the admin is.
  'lib/core/session/preview_firebase.dart',
  // Push belongs to this device's own user, the admin.
  'lib/services/push_service.dart',
  // App errors are recorded by the signed-in admin, also in a preview.
  'lib/services/error_reporter.dart',
};

/// Single uses in other files, exactly as written there.
const _allowedLines = {
  'lib/services/auth_service.dart': [
    // An admin creating an account signs it up on a throw-away app.
    'FirebaseAuth.instanceFor(app: secondaryApp)',
  ],
};

final _instance = RegExp(
    r'\bFirebase(Auth|Firestore|Functions|Storage|Messaging|AppCheck|AI)\s*\.\s*instance(For)?\b');

Map<String, String> _sources(String root) => {
      for (final f in Directory(root).listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          f.path.replaceAll('\\', '/'):
              f.readAsStringSync().replaceAll(RegExp(r'^\s*//.*$', multiLine: true), ''),
    };

void main() {
  test('pages and services never use the app\'s own Firebase directly', () {
    final found = <String>[];
    _sources('lib').forEach((path, source) {
      if (_allowed.contains(path)) return;
      var rest = source;
      for (final line in _allowedLines[path] ?? const <String>[]) {
        rest = rest.replaceFirst(line, '');
      }
      for (final m in _instance.allMatches(rest)) {
        found.add('$path: ${m[0]} -> use ActiveFirebase');
      }
    });
    expect(found, isEmpty);
  });

  test('FirestoreService takes its Firebase once, in the constructor', () {
    // A read at the time of a save could already be the admin's again.
    final late = [
      for (final e in _sources('lib/services/firestore').entries)
        if (e.value.contains('ActiveFirebase.')) e.key,
    ];
    expect(late, isEmpty);
  });

  test('the holder is on the app\'s own Firebase until a preview starts', () {
    addTearDown(() => ActiveFirebase.use(null));
    expect(ActiveFirebase.isPreview, isFalse);
    ActiveFirebase.use(_FakeApp());
    expect(ActiveFirebase.isPreview, isTrue);
    ActiveFirebase.use(null);
    expect(ActiveFirebase.isPreview, isFalse);
  });
}

class _FakeApp extends Fake implements FirebaseApp {}
