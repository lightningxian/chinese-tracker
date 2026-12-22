import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';

void main() {
  group('friendlyError (review 2026-12-09)', () {
    test('keeps messages our own code wrote', () {
      expect(friendlyError(Exception('This class is full.')), 'This class is full.');
      expect(friendlyError(StateError('Term not found.')), 'Term not found.');
      expect(
        friendlyError(FirebaseFunctionsException(
            code: 'failed-precondition', message: 'Already booked.')),
        'Already booked.',
      );
    });

    test('turns Firebase codes into plain words', () {
      expect(
        friendlyError(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied')),
        contains('not allowed'),
      );
      expect(
        friendlyError(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
        contains('No connection'),
      );
      expect(
        friendlyError(FirebaseFunctionsException(code: 'internal', message: 'INTERNAL')),
        contains('Something went wrong'),
      );
    });

    test('never shows a programming error raw', () {
      expect(friendlyError(TypeError()), contains('Something went wrong'));
      expect(friendlyError(null), contains('Something went wrong'));
    });
  });

  // Owner 2026-12-22: the admin's preview.
  group('in a preview', () {
    final denied =
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');

    setUp(() => ActiveFirebase.use(_FakeApp()));
    tearDown(() {
      ActiveFirebase.use(null);
      LoadErrors.reset();
      LoadErrors.messengerKey = null;
    });

    test('a refused action says it is only a preview', () {
      expect(friendlyError(denied), contains('only a preview'));
      expect(
        friendlyError(FirebaseException(
            plugin: 'firebase_storage', code: 'unauthorized')),
        contains('only a preview'),
      );
      expect(
        friendlyError(FirebaseFunctionsException(
            code: 'permission-denied', message: 'Teachers only.')),
        contains('only a preview'),
      );
    });

    test('other problems keep their own words', () {
      expect(
        friendlyError(FirebaseException(
            plugin: 'cloud_firestore', code: 'unavailable')),
        contains('No connection'),
      );
      expect(
        friendlyError(FirebaseFunctionsException(
            code: 'failed-precondition', message: 'Already booked.')),
        'Already booked.',
      );
    });

    test('the server\'s reason counts, also just after the preview closed', () {
      ActiveFirebase.use(null);
      expect(
        friendlyError(FirebaseFunctionsException(
            code: 'permission-denied',
            message: 'No.',
            details: {'reason': 'preview'})),
        contains('only a preview'),
      );
      expect(friendlyError(denied), contains('not allowed'));
    });

    testWidgets('a refused list is not reported as an app error',
        (tester) async {
      final reported = <Object>[];
      await _open(tester, reported);
      LoadErrors.notice(denied, null);
      await tester.pump();
      expect(reported, isEmpty);
      expect(find.textContaining('only a preview'), findsOneWidget);

      LoadErrors.notice(StateError('broken'), null);
      expect(reported, hasLength(1));
    });

    testWidgets('no notice while the pages are being swapped', (tester) async {
      final reported = <Object>[];
      await _open(tester, reported);
      LoadErrors.quiet = true;
      LoadErrors.notice(StateError('broken'), null);
      await tester.pump();
      expect(reported, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  testWidgets('outside a preview a refused list is reported as before',
      (tester) async {
    addTearDown(() {
      LoadErrors.reset();
      LoadErrors.messengerKey = null;
    });
    final reported = <Object>[];
    await _open(tester, reported);
    LoadErrors.notice(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
        null);
    await tester.pump();
    expect(reported, hasLength(1));
    expect(find.textContaining('could not load'), findsOneWidget);
  });
}

Future<void> _open(WidgetTester tester, List<Object> reported) async {
  final key = GlobalKey<ScaffoldMessengerState>();
  LoadErrors.reset();
  LoadErrors.messengerKey = key;
  LoadErrors.signedIn = () => true;
  LoadErrors.report = (error, stack, {required where}) => reported.add(error);
  await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: key, home: const Scaffold(body: SizedBox())));
}

class _FakeApp extends Fake implements FirebaseApp {}
