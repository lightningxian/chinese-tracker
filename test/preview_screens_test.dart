// Preview (owner 2026-12-22): the Preview page, "View as" on the profile
// pages, and what the student, teacher and parent pages leave out in a preview.
import 'dart:async';

import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/core/session/preview_session.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';
import 'package:chinese_tracker/core/utils/shell_route_utils.dart';
import 'package:chinese_tracker/core/widgets/app_shell.dart';
import 'package:chinese_tracker/core/widgets/change_password_card.dart';
import 'package:chinese_tracker/core/widgets/contact_centre_button.dart';
import 'package:chinese_tracker/core/widgets/delete_account_card.dart';
import 'package:chinese_tracker/core/widgets/notification_sheet.dart';
import 'package:chinese_tracker/core/widgets/profile_widgets.dart';
import 'package:chinese_tracker/core/widgets/teacher_student_link_card.dart';
import 'package:chinese_tracker/features/admin/admin_shell.dart';
import 'package:chinese_tracker/features/admin/preview/preview_page.dart';
import 'package:chinese_tracker/features/admin/preview/view_as_button.dart';
import 'package:chinese_tracker/features/admin/user_profile_pages.dart';
import 'package:chinese_tracker/features/parent/parent_payments_tab.dart';
import 'package:chinese_tracker/features/parent/parent_profile_tab.dart';
import 'package:chinese_tracker/features/parent/parent_shell.dart';
import 'package:chinese_tracker/features/student/student_lessons_tab.dart';
import 'package:chinese_tracker/features/student/student_payments_tab.dart';
import 'package:chinese_tracker/features/student/student_profile_tab.dart';
import 'package:chinese_tracker/features/teacher/student_detail_screen.dart';
import 'package:chinese_tracker/features/teacher/teacher_profile_tab.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_notification.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/landing_content.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:chinese_tracker/services/locale_controller.dart';
import 'package:chinese_tracker/services/payment_service.dart';
import 'package:chinese_tracker/services/preview_service.dart';
import 'package:chinese_tracker/services/push_service.dart';
import 'package:chinese_tracker/services/theme_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
// Comes with firebase_core; only its test helper is used.
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Session extends PreviewSession {
  @override
  PreviewInfo? current;
  @override
  bool busy = false;
  PreviewEnd? end;
  Object? fail;
  Completer<void>? hold;
  final opened = <String>[];
  Map<String, String> childLevels = const {};

  @override
  Future<void> open({
    String? accountId,
    String? viewUid,
    String? level,
    Map<String, String> childLevels = const {},
    required String returnTo,
  }) async {
    opened.add('account=$accountId view=$viewUid level=$level from=$returnTo');
    this.childLevels = childLevels;
    await hold?.future;
    if (fail case final e?) throw e;
  }

  @override
  Future<void> close() async {}

  @override
  PreviewEnd? takeEnd() {
    final e = end;
    end = null;
    return e;
  }
}

class _Auth extends ChangeNotifier implements AuthService {
  _Auth(this.appUser);
  @override
  final AppUser? appUser;
  @override
  Future<void> refreshProfile() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Accounts extends Fake implements PreviewService {
  _Accounts(this.list);
  final Stream<List<PreviewAccount>> list;
  final calls = <String>[];

  @override
  Stream<List<PreviewAccount>> watchAccounts(String adminUid) => list;

  @override
  Future<String> createAccount({
    required PreviewKind kind,
    String name = '',
    String nameChinese = '',
    String level = '',
  }) async {
    calls.add('create ${kind.name}|$name|$nameChinese|$level');
    return 'new';
  }

  @override
  Future<void> removeAccount(String id) async => calls.add('remove $id');
}

/// Counts what the page asks of this device's notifications.
class _Push extends ChangeNotifier implements PushService {
  final synced = <String>[];
  @override
  bool get supported => true;
  @override
  bool get enabled => false;
  @override
  bool get blocked => false;
  @override
  bool get busy => false;
  @override
  Future<void> sync(String uid) async => synced.add(uid);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The Firebase app of a preview, for [ActiveFirebase.use]. Nothing answers
/// behind it.
class _FakeApp extends Fake implements FirebaseApp {
  @override
  String get name => 'preview';
  @override
  FirebaseOptions get options => const FirebaseOptions(
      apiKey: 'k', appId: 'a', messagingSenderId: 'm', projectId: 'p', storageBucket: 'b');
  @override
  bool get isAutomaticDataCollectionEnabled => false;
}

class _Payments extends Fake implements PaymentService {
  final opened = <String?>[];
  @override
  Future<void> openPayment(String? redirectUrl) async => opened.add(redirectUrl);
}

class _SignedIn extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _User();
}

class _User extends Fake implements User {
  @override
  String get uid => 'p1';
}

/// People to read, and a list of what was written. Live lists stay empty.
class _Db extends Fake implements FirebaseFirestore {
  _Db([Map<String, Map<String, dynamic>>? people]) : people = people ?? {};
  final Map<String, Map<String, dynamic>> people;
  final writes = <String>[];

  /// What a live list of a collection answers; nothing when it is not here.
  final rows = <String, Map<String, Map<String, dynamic>>>{};
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, path);
}

// ignore: subtype_of_sealed_class
class _Collection extends Fake implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.path);
  final _Db db;
  @override
  final String path;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) => _Doc(this, id!);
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
  Query<Map<String, dynamic>> orderBy(Object field, {bool descending = false}) => this;
  @override
  Query<Map<String, dynamic>> limit(int limit) => this;
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      switch (db.rows[path]) {
        null => const Stream.empty(),
        final rows => Stream.value(_List([for (final e in rows.entries) _Row(e.key, e.value)])),
      };
}

class _List extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  _List(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

// ignore: subtype_of_sealed_class
class _Row extends Fake implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _Row(this.id, this._data);
  @override
  final String id;
  final Map<String, dynamic> _data;
  @override
  bool get exists => true;
  @override
  Map<String, dynamic> data() => _data;
}

// ignore: subtype_of_sealed_class
class _Doc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.at, this.id);
  final _Collection at;
  @override
  final String id;
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) async =>
      _Snap(id, at.db.people[id]);
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      const Stream.empty();
  @override
  Future<void> update(Map<Object, Object?> data) async =>
      at.db.writes.add('${at.path}/$id');
}

// ignore: subtype_of_sealed_class
class _Snap extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snap(this.id, this._data);
  @override
  final String id;
  final Map<String, dynamic>? _data;
  @override
  bool get exists => _data != null;
  @override
  Map<String, dynamic>? data() => _data;
}

const _admin = AppUser(uid: 'admin1', email: '', name: 'Admin', role: 'admin');
const _teacher = AppUser(uid: 't1', email: 't@x', name: 'Guru Wang', role: 'teacher');
const _parent = AppUser(
    uid: 'par1', email: 'p@x', name: 'Ibu Ani', role: 'parent', studentIds: ['s1']);
const _student = AppUser(
    uid: 's1', email: 's@x', name: 'Budi', role: 'student', level: 'HSK 3', parentCode: 'ABC234');

void main() {
  late _Session session;
  late _Push push;
  late _Db db;

  // The teacher pages make their own timetable service.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LoadErrors.quiet = true;
    ContactCentreButton.readContent = () async => const LandingContent();
    session = _Session();
    push = _Push();
    db = _Db();
  });
  tearDown(() {
    ActiveFirebase.use(null);
    LoadErrors.reset();
  });

  /// [child] at [path], as [viewer] sees it.
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    AppUser viewer = _admin,
    String path = '/admin/users/s1',
    double width = 1300,
    bool shell = false,
  }) async {
    tester.view.physicalSize = Size(width, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final page = GoRoute(path: path, builder: (_, __) => child);
    final router = GoRouter(
      initialLocation: path,
      routes: [
        if (shell)
          ShellRoute(builder: (_, __, child) => AdminShell(child: child), routes: [page])
        else
          page,
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<PreviewSession>.value(value: session),
        ChangeNotifierProvider<AuthService>(create: (_) => _Auth(viewer)),
        ChangeNotifierProvider<PushService>.value(value: push),
        ChangeNotifierProvider(create: (_) => LocaleController(deviceLocale: const Locale('en'))),
        ChangeNotifierProvider(create: (_) => ThemeController()),
        Provider(create: (_) => FirestoreService(
            firestore: db, auth: _SignedIn(), preview: session.current != null)),
      ],
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        routerConfig: router,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  group('the Preview page', () {
    const accounts = [
      PreviewAccount(id: 'p1', kind: PreviewKind.student, name: 'Admin Student', level: 'HSK 2'),
      PreviewAccount(id: 'p2', kind: PreviewKind.teacher, name: 'Admin Teacher'),
    ];

    Future<_Accounts> open(WidgetTester tester, Stream<List<PreviewAccount>> list,
        {double width = 1300}) async {
      final service = _Accounts(list);
      await pump(tester, PreviewPage(embedded: true, service: service),
          path: '/admin/preview', width: width);
      return service;
    }

    testWidgets('loading is not "none"', (tester) async {
      await open(tester, const Stream.empty());
      expect(find.textContaining('no preview accounts yet'), findsNothing);
      expect(find.text('Add Admin Student'), findsNothing);
    });

    testWidgets('an empty page has the two add buttons', (tester) async {
      final service = await open(tester, Stream.value(const []));
      expect(find.textContaining('no preview accounts yet'), findsOneWidget);
      expect(find.text('Add Admin Teacher'), findsOneWidget);

      await tester.tap(find.text('Add Admin Student'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HSK 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HSK 4').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(service.calls, ['create student|Admin Student||HSK 4']);

      // A parent has a name and nothing else.
      await tester.tap(find.text('Add Admin Parent'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('HSK level'), findsNothing);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(service.calls.last, 'create parent|Admin Parent||');

      // A teacher has no level.
      await tester.tap(find.text('Add Admin Teacher'));
      await tester.pumpAndSettle();
      expect(find.text('HSK level'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.calls, hasLength(2));
    });

    testWidgets('says who the child of the sample parent is', (tester) async {
      const parent = PreviewAccount(id: 'p3', kind: PreviewKind.parent, name: 'Admin Parent');
      await open(tester, Stream.value(const [parent]));
      expect(find.textContaining('No child yet'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(tester, Stream.value(const [...accounts, parent]), width: 320);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('No child yet'), findsNothing);
      expect(find.text('Your Admin Student is shown as the child.'), findsOneWidget);
      // The level picked on the student's card goes along.
      await tester.tap(find.text('HSK 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HSK 5').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open').last);
      await tester.pumpAndSettle();
      expect(session.opened, ['account=p3 view=null level=null from=/admin/preview']);
      expect(session.childLevels, {'p1': 'HSK 5'});
    });

    testWidgets('opens an account at the chosen level and comes back here', (tester) async {
      await open(tester, Stream.value(accounts));
      await tester.tap(find.text('HSK 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HSK 5').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open').last);
      await tester.pumpAndSettle();
      expect(session.opened, [
        'account=p1 view=null level=HSK 5 from=/admin/preview',
        'account=p2 view=null level=null from=/admin/preview',
      ]);
    });

    testWidgets('one opening at a time, and a failure is said', (tester) async {
      session
        ..hold = Completer()
        ..fail = StateError('Try again later');
      await open(tester, Stream.value(accounts));
      await tester.tap(find.text('Open').first);
      await tester.pump();
      await tester.tap(find.text('Open').last, warnIfMissed: false);
      await tester.pump();
      expect(session.opened, hasLength(1));
      session.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Try again later'), findsOneWidget);
      expect(find.text('Open'), findsNWidgets(2));
    });

    testWidgets('removes only after a yes', (tester) async {
      final service = await open(tester, Stream.value(accounts));
      await tester.tap(find.byTooltip('Remove').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Remove Admin Teacher?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.calls, isEmpty);
      await tester.tap(find.byTooltip('Remove').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(service.calls, ['remove p2']);
    });

    testWidgets('fits a small phone', (tester) async {
      await open(
        tester,
        Stream.value(const [
          PreviewAccount(
              id: 'p1',
              kind: PreviewKind.student,
              name: 'Admin Student with a very long name for the whole centre',
              nameChinese: '王小明',
              level: 'HSK 2'),
        ]),
        width: 320,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('has its line in the menu, and tells why a preview closed', (tester) async {
      session.end = PreviewEnd.openedElsewhere;
      await pump(tester, PreviewPage(embedded: true, service: _Accounts(Stream.value(accounts))),
          path: '/admin/preview', shell: true);
      await tester.pump();
      expect(find.textContaining('opened in another tab or device'), findsOneWidget);
      expect(session.end, isNull);
      // In the menu and as the title of the page.
      expect(find.text('Preview'), findsNWidgets(2));
      // A page of the menu has no arrow back.
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });

    test('has its own line and title', () {
      expect(ShellRouteUtils.adminTabIndexForLocation('/admin/preview'),
          ShellRouteUtils.adminPreviewPage);
      expect(
          ShellRouteUtils.adminTitleForLocation(
              lookupAppLocalizations(const Locale('en')), '/admin/preview'),
          'Preview');
    });
  });

  group('View as', () {
    AppUser person(String role, {bool active = true, String? status}) => AppUser(
        uid: 'u', email: '', name: 'U', role: role, active: active, status: status);

    test('only for people the server lets an admin view', () {
      for (final (user, can) in [
        (person('student'), true),
        (person('student', status: 'active'), true),
        (person('student', status: ''), true),
        (person('student', status: 'pending'), false),
        (person('student', status: 'rejected'), false),
        (person('student', active: false), false),
        (person('teacher'), true),
        (person('teacher', active: false), false),
        (person('parent'), true),
        (person('parent', active: false), false),
        (person('admin'), false),
      ]) {
        expect(ViewAsButton.canView(user), can,
            reason: '${user.role} ${user.status} ${user.active}');
      }
    });

    const label = 'View as this student';
    Map<String, Map<String, dynamic>> budi({String? status}) => {
          's1': {
            'role': 'student',
            'name': 'Budi',
            'email': 's@x',
            if (status != null) 'status': status,
          },
        };

    for (final width in [1300.0, 390.0]) {
      testWidgets('on a student page, $width wide', (tester) async {
        db = _Db(budi());
        await pump(tester, const StudentDetailScreen(studentId: 's1', embedded: true),
            width: width);
        await tester.tap(find.text(label));
        await tester.pump();
        expect(session.opened, ['account=null view=s1 level=null from=/admin/users/s1']);
      });
    }

    testWidgets('not for a teacher, nor on a student who waits for approval', (tester) async {
      db = _Db(budi());
      await pump(tester, const StudentDetailScreen(studentId: 's1', embedded: true),
          viewer: _teacher);
      expect(find.text('Budi'), findsWidgets);
      expect(find.text(label), findsNothing);

      db = _Db(budi(status: 'pending'));
      await pump(tester, const StudentDetailScreen(key: Key('2'), studentId: 's1', embedded: true));
      expect(find.text('Budi'), findsWidgets);
      expect(find.text(label), findsNothing);
    });

    testWidgets('on a teacher page; a refusal is said and the page stays', (tester) async {
      session.fail = StateError('Not now');
      await pump(tester, StaffProfilePage(user: _teacher, onPhoto: () {}, embedded: true),
          path: '/admin/users/t1');
      await tester.tap(find.text('View as this teacher'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.opened, ['account=null view=t1 level=null from=/admin/users/t1']);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('View as this teacher'), findsOneWidget);
    });

    testWidgets('on a parent page', (tester) async {
      await pump(tester, ParentProfilePage(user: _parent, onPhoto: () {}, embedded: true),
          path: '/admin/users/par1');
      await tester.tap(find.text('View as this parent'));
      await tester.pump();
      expect(session.opened, ['account=null view=par1 level=null from=/admin/users/par1']);
    });

    testWidgets('not on the page of another admin', (tester) async {
      await pump(tester, StaffProfilePage(user: _admin, onPhoto: () {}, embedded: true));
      expect(find.byType(ViewAsButton), findsNothing);
    });
  });

  group('the profile tab', () {
    /// What only the person themselves may do.
    const own = [
      ChangePasswordCard,
      ProfileSaveButton,
      ProfileSignOutButton,
    ];

    testWidgets('of a student only shows in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      await pump(tester, const Scaffold(body: StudentProfileTab(user: _student)),
          viewer: _student, path: '/student');
      for (final type in [...own, DeleteAccountCard]) {
        expect(find.byType(type), findsNothing, reason: '$type');
      }
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
      expect(push.synced, isEmpty);
      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.where((f) => f.enabled ?? true).map((f) => f.controller?.text),
          ['s@x']); // the e-mail is always read only
      // A code that exists is part of what the student sees.
      expect(find.text('ABC234'), findsOneWidget);
    });

    testWidgets('makes no parent code in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      await pump(
          tester,
          const Scaffold(
              body: StudentProfileTab(
                  user: AppUser(uid: 's2', email: '', name: 'Ani', role: 'student'))),
          viewer: _student,
          path: '/student');
      expect(find.byIcon(Icons.vpn_key_outlined), findsNothing);
    });

    testWidgets('of a student is whole in the real app', (tester) async {
      await pump(tester, const Scaffold(body: StudentProfileTab(user: _student)),
          viewer: _student, path: '/student');
      for (final type in [...own, DeleteAccountCard]) {
        expect(find.byType(type), findsOneWidget, reason: '$type');
      }
      expect(find.byIcon(Icons.camera_alt_outlined), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
      expect(push.synced, ['s1']);
    });

    testWidgets('of a teacher only shows in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      await pump(tester, const Scaffold(body: TeacherProfileTab(user: _teacher)),
          viewer: _teacher, path: '/teacher');
      expect(find.text('Guru Wang'), findsWidgets);
      for (final type in [...own, TeacherStudentLinkCard]) {
        expect(find.byType(type), findsNothing, reason: '$type');
      }
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(push.synced, isEmpty);
    });
  });

  group('the parent\'s app', () {
    testWidgets('profile only shows in a preview, and is whole in the real app', (tester) async {
      for (final preview in [true, false]) {
        ActiveFirebase.use(preview ? _FakeApp() : null);
        await tester.pumpWidget(const SizedBox());
        await pump(tester, const Scaffold(body: ParentProfileTab(parent: _parent)),
            viewer: _parent, path: '/parent');
        expect(find.text('Ibu Ani'), findsOneWidget);
        for (final own in [
          find.byType(ChangePasswordCard),
          find.byType(DeleteAccountCard),
          find.byIcon(Icons.logout),
        ]) {
          expect(own, preview ? findsNothing : findsOneWidget);
        }
        expect(push.synced, preview ? isEmpty : ['par1']);
      }
    });

    testWidgets('has no sign-out in a preview', (tester) async {
      for (final preview in [true, false]) {
        ActiveFirebase.use(preview ? _FakeApp() : null);
        await tester.pumpWidget(const SizedBox());
        await pump(tester, const ParentShell(), viewer: _parent, path: '/parent');
        expect(tester.widget<AppShellScaffold>(find.byType(AppShellScaffold)).onSignOut,
            preview ? isNull : isNotNull);
      }
    });
  });

  group('the homework list', () {
    Future<void> open(WidgetTester tester, {required String viewUid}) async {
      final item = {
        'title': 'Lesson 1',
        'isPublished': true,
        'bankSheets': ['S1'],
        'exerciseId': 'e1',
      };
      db.rows.addAll({
        'exercises': {'e1': item},
        'exercise_assignments': {'e1_s1': item},
      });
      db.people['e1'] = item;
      session.current = PreviewInfo(
          kind: PreviewKind.student, name: 'x', viewUid: viewUid, expiresAt: DateTime(2027));
      await pump(
        tester,
        Scaffold(
          body: StudentLessonsTab(
            contentOwnerId: 'c1',
            student: AppUser(
                uid: viewUid.isEmpty ? 'p1' : viewUid, email: '', name: 'x', role: 'student'),
          ),
        ),
        path: '/student',
      );
      // One list after the other.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Lesson 1'), findsOneWidget);
    }

    testWidgets('of the sample student says it is a sample', (tester) async {
      await open(tester, viewUid: '');
      expect(find.textContaining('Sample homework'), findsOneWidget);
    });

    testWidgets('of a real student does not', (tester) async {
      await open(tester, viewUid: 's1');
      expect(find.textContaining('Sample homework'), findsNothing);
    });
  });

  group('Pay now', () {
    Future<_Payments> pay(WidgetTester tester, {bool parent = false}) async {
      final payments = _Payments();
      db.rows['invoices'] = {
        'i1': {
          'studentId': 's1',
          'status': 'pending',
          'amount': 1000,
          'redirectUrl': 'https://pay.test/i1',
        },
      };
      await pump(
        tester,
        Provider<PaymentService>.value(
          value: payments,
          child: Scaffold(
              body: parent
                  ? const ParentPaymentsTab(child: _student)
                  : const StudentPaymentsTab(student: _student)),
        ),
        viewer: _student,
        path: '/student',
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Pay now'));
      await tester.pump();
      return payments;
    }

    testWidgets('opens no payment page in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      expect((await pay(tester)).opened, isEmpty);
      expect(find.textContaining('only a preview'), findsOneWidget);
    });

    testWidgets('of a parent: the same', (tester) async {
      expect((await pay(tester, parent: true)).opened, ['https://pay.test/i1']);
      await tester.pumpWidget(const SizedBox());
      ActiveFirebase.use(_FakeApp());
      expect((await pay(tester, parent: true)).opened, isEmpty);
      expect(find.textContaining('only a preview'), findsOneWidget);
    });

    testWidgets('opens it in the real app', (tester) async {
      expect((await pay(tester)).opened, ['https://pay.test/i1']);
    });
  });

  group('the bell', () {
    Future<void> tapNotice(WidgetTester tester) async {
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showNotificationsSheet(
              context: context,
              role: 'student',
              onSelectTab: (_) {},
              notifications: const [
                AppNotification(
                    id: 'n1',
                    kind: NotificationKind.homework,
                    title: 'New homework',
                    body: '',
                    forRole: 'student'),
              ],
            ),
            child: const Text('bell'),
          ),
        ),
        path: '/student',
      );
      await tester.tap(find.text('bell'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New homework'));
      await tester.pumpAndSettle();
      expect(find.text('New homework'), findsNothing); // it still opens
    }

    testWidgets('marks nothing as read in a preview', (tester) async {
      ActiveFirebase.use(_FakeApp());
      await tapNotice(tester);
      expect(db.writes, isEmpty);
    });

    testWidgets('marks a notice as read in the real app', (tester) async {
      await tapNotice(tester);
      expect(db.writes, ['notifications/n1']);
    });
  });
}
