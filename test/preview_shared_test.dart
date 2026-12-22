import 'dart:async';

import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/core/session/preview_session.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';
import 'package:chinese_tracker/core/widgets/delete_account_card.dart';
import 'package:chinese_tracker/core/widgets/teacher_student_link_card.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-22: what the preview changes in the shared parts of the app
/// (the sample student's homework, the two profile cards).
void main() {
  group('sample homework', () {
    Exercise package(int n,
            {bool published = true, bool old = false, String? level}) =>
        Exercise(
          id: 'e$n',
          title: 'Package $n',
          instructions: '',
          teacherId: 't1',
          questions: const [],
          order: 0,
          type: ExerciseType.multipleChoice,
          isPublished: published,
          level: level,
          bankSheets: old ? const [] : const ['S1'],
        );

    test('at most eight, newest first, only what can be opened', () {
      final list = sampleHomework([
        package(1, published: false),
        package(2, old: true),
        for (var i = 3; i < 20; i++) package(i),
      ], 'p1');
      expect(list.map((a) => a.exercise.id),
          ['e3', 'e4', 'e5', 'e6', 'e7', 'e8', 'e9', 'e10']);
      expect(list.first.assignment.id, 'e3_p1');
      expect(list.first.assignment.studentId, 'p1');
      expect(list.first.assignment.dueDate, isNull);
    });

    test('is of the level the admin chose, or any level when it has none', () {
      final all = [
        package(1, level: 'HSK 3'),
        package(2, level: 'HSK 1'),
        package(3, level: 'hsk1'),
        package(4),
      ];
      List<String> ids(String? level) => sampleHomework(all, 'p1', level: level)
          .map((a) => a.exercise.id)
          .toList();
      expect(ids('HSK 1'), ['e2', 'e3']);
      expect(ids('HSK 3'), ['e1']);
      expect(ids('HSK 6'), ['e1', 'e2', 'e3', 'e4']);
      expect(ids(null), hasLength(4));
    });

    Future<_Db> listen({required bool preview, required String student}) async {
      final db = _Db();
      final service = FirestoreService(
          firestore: db, auth: _Auth('p1'), preview: preview);
      final sub = service.watchAssignedExercisesForStudent(student).listen((_) {});
      addTearDown(sub.cancel);
      return db;
    }

    test('is read only for the sample student of a preview', () async {
      expect((await listen(preview: true, student: 'p1')).collections,
          ['exercises']);
      // The same preview standing for a real student, and the real app.
      expect((await listen(preview: true, student: 's1')).collections,
          ['exercise_assignments']);
      expect((await listen(preview: false, student: 'p1')).collections,
          ['exercise_assignments']);
    });
  });

  test('saving a package as Admin Teacher says it is only a preview', () async {
    ActiveFirebase.use(_FakeApp());
    addTearDown(() => ActiveFirebase.use(null));
    final service =
        FirestoreService(firestore: _Db(), auth: _Auth('p1'), preview: true);
    for (final work in [
      () => service.setExercisesPublished(['e1'], true),
      () => service.deleteExercise('e1'),
    ]) {
      Object? error;
      try {
        await work();
      } catch (e) {
        error = e;
      }
      expect(friendlyError(error), contains('only a preview'));
    }
  });

  group('profile cards', () {
    tearDown(() => ActiveFirebase.use(null));

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(children: [
              const DeleteAccountCard(),
              const TeacherStudentLinkCard(teacherId: 't1'),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDeleteAccountDialog(context),
                  child: const Text('delete'),
                ),
              ),
            ]),
          ),
        ));

    testWidgets('are hidden in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      await pump(tester);
      expect(find.byIcon(Icons.person_remove_outlined), findsNothing);
      expect(find.text('Student linking'), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      await tester.tap(find.text('delete'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('are there in the real app', (tester) async {
      await pump(tester);
      await tester.pump();
      expect(find.byIcon(Icons.person_remove_outlined), findsOneWidget);
      expect(find.text('Student linking'), findsOneWidget);
      await tester.tap(find.text('delete'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  test('the bar names the person and the level', () {
    final until = DateTime(2026);
    final sample = PreviewInfo(
        kind: PreviewKind.student,
        name: 'Admin Student',
        level: 'HSK 3',
        expiresAt: until);
    expect(sample.label, 'Admin Student (HSK 3)');
    expect(sample.isSample, isTrue);
    final real = PreviewInfo(
        kind: PreviewKind.teacher, name: '王老师', viewUid: 't1', expiresAt: until);
    expect(real.label, '王老师');
    expect(real.isSample, isFalse);
  });
}

class _FakeApp extends Fake implements FirebaseApp {}

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.uid);
  final String uid;
  @override
  User? get currentUser => _User(uid);
}

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
}

/// Remembers which collections were listened to; no data ever comes.
class _Db extends Fake implements FirebaseFirestore {
  final collections = <String>[];
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    collections.add(path);
    return _Collection();
  }
}

// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  Query<Map<String, dynamic>> where(Object field,
          {Object? isEqualTo,
          Object? isNotEqualTo,
          Object? isLessThan,
          Object? isLessThanOrEqualTo,
          Object? isGreaterThan,
          Object? isGreaterThanOrEqualTo,
          Object? arrayContains,
          Iterable<Object?>? arrayContainsAny,
          Iterable<Object?>? whereIn,
          Iterable<Object?>? whereNotIn,
          bool? isNull}) =>
      this;
  @override
  Query<Map<String, dynamic>> orderBy(Object field, {bool descending = false}) =>
      this;
  @override
  Query<Map<String, dynamic>> limit(int limit) => this;
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      const Stream.empty();
}
