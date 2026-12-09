import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
