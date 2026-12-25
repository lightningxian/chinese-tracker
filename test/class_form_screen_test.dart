// ignore_for_file: subtype_of_sealed_class
// 2026-12-25: the form of one class, as an admin and as a teacher.
import 'package:chinese_tracker/features/teaching/class_words.dart';
import 'package:chinese_tracker/features/teacher/teacher_session_form_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/services/class_service.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _Data implements ClassEditData {
  final calls = <Map<String, dynamic>>[];
  final answers = <Object>[];

  @override
  Future<List<ConflictReason>> saveClass(Map<String, dynamic> input) async {
    calls.add(input);
    final a = answers.removeAt(0);
    if (a is Exception) throw a;
    return a as List<ConflictReason>;
  }

  @override
  Future<MoveResult> moveSession(Map<String, dynamic> input) =>
      throw UnimplementedError();
}

class _User extends Fake implements QueryDocumentSnapshot<Map<String, dynamic>> {
  @override
  String get id => 't2';
  @override
  bool get exists => true;
  @override
  Map<String, dynamic> data() =>
      {'name': 'Bu Sari', 'role': 'teacher', 'email': 't2@example.com'};
}

class _Snap extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs => [_User()];
}

class _Users extends Fake implements CollectionReference<Map<String, dynamic>> {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #snapshots
          ? Stream<QuerySnapshot<Map<String, dynamic>>>.value(_Snap())
          : this;
}

class _Db extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => _Users();
}

void main() {
  Future<void> open(WidgetTester tester, _Data data, {required bool admin}) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: TextButton(
              onPressed: () => context.push('/new'), child: const Text('list')),
        ),
      ),
      GoRoute(
        path: '/new',
        builder: (_, __) => Scaffold(
          body: TeacherSessionFormScreen(
            teacherId: admin ? 'admin' : 't1',
            isAdmin: admin,
            embedded: true,
            initialDate: DateTime(2099, 1, 5),
            data: data,
            rooms: Stream.value(const ['Main', 'Sub Room']),
          ),
        ),
      ),
    ]);
    await tester.pumpWidget(Provider<FirestoreService>.value(
      value: FirestoreService(firestore: _Db()),
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.tap(find.text('list'));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String label, String value) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(value).last);
    await tester.pumpAndSettle();
  }

  testWidgets('an admin must pick a teacher and a room; a clash stays on the page',
      (tester) async {
    final data = _Data()
      ..answers.addAll([
        const ClassConflictException(
            [ConflictReason(code: 'room', text: 'Main is taken by Kelas B.')]),
        const [ConflictReason(code: 'past', text: 'That time has passed.')],
      ]);
    await open(tester, data, admin: true);
    final create = find.byType(FilledButton).last;
    await tester.enterText(find.byType(TextFormField).first, 'Kelas pengganti');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Pick a teacher.'), findsOneWidget);
    expect(find.text('Pick a room.'), findsOneWidget);
    expect(data.calls, isEmpty);

    await pick(tester, 'Teacher', 'Bu Sari');
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main').last);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.textContaining('Main is taken by Kelas B.'), findsOneWidget);

    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.byType(TeacherSessionFormScreen), findsNothing);
    expect(find.textContaining('That time has passed.'), findsOneWidget);
    final sent = data.calls.last;
    expect((sent['teacherId'], sent['room'], sent['date'], sent['capacity']),
        ('t2', 'Main', '2099-01-05', 8));
    expect(sent['bookable'], isTrue);
  });

  testWidgets('a teacher sees no teacher box and saves their own class',
      (tester) async {
    final data = _Data()..answers.add(const <ConflictReason>[]);
    await open(tester, data, admin: false);
    expect(find.text('Teacher'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'Kelas tambahan');
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sub Room').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(data.calls.single['teacherId'], 't1');
    expect(data.calls.single['bookable'], isFalse);
  });

  testWidgets('a refusal below the edge of the screen scrolls into view, again on the next one',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> show({required Object about, required bool refused}) =>
        tester.pumpWidget(MaterialApp(
          home: SingleChildScrollView(
            controller: scroll,
            child: Column(children: [
              const SizedBox(height: 1500),
              if (refused)
                ShowWhenItAppears(about: about, child: const SizedBox(height: 80)),
              const SizedBox(height: 60),
            ]),
          ),
        ));
    await show(about: 1, refused: false);
    expect(scroll.offset, 0);
    await show(about: 1, refused: true);
    await tester.pumpAndSettle();
    expect(scroll.offset, 1580 - 600);
    scroll.jumpTo(0);
    await show(about: 2, refused: true);
    await tester.pumpAndSettle();
    expect(scroll.offset, 1580 - 600);
  });
}
