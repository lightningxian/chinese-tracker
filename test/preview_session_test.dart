import 'dart:async';

import 'package:chinese_tracker/core/router/app_router.dart';
import 'package:chinese_tracker/core/session/active_firebase.dart';
import 'package:chinese_tracker/core/session/app_session.dart';
import 'package:chinese_tracker/core/session/preview_bar.dart';
import 'package:chinese_tracker/core/session/preview_controller.dart';
import 'package:chinese_tracker/core/session/preview_firebase.dart';
import 'package:chinese_tracker/core/session/preview_session.dart';
import 'package:chinese_tracker/core/theme/app_theme.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';
import 'package:chinese_tracker/features/legal/privacy_policy_page.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/placement.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:chinese_tracker/services/error_reporter.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:chinese_tracker/services/locale_controller.dart';
import 'package:chinese_tracker/services/preview_service.dart';
import 'package:chinese_tracker/services/push_service.dart';
import 'package:chinese_tracker/services/theme_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner 2026-12-22 (Preview): an admin's app and the preview change places
/// as whole trees, and never meet each other's Firebase.
void main() {
  late _Service service;
  late _Firebase firebase;
  late PreviewController session;
  late List<String> log;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    log = [];
    service = _Service(log);
    firebase = _Firebase(log);
    session = PreviewController(service: service, firebase: firebase);
  });

  tearDown(() {
    session.dispose();
    ActiveFirebase.use(null);
    LoadErrors.reset();
  });

  Future<void> pumpHost(WidgetTester tester) => tester.pumpWidget(SessionHost(
        controller: session,
        builder: (c) => _Probe(
          name: c.user?.uid ?? 'admin',
          startAt: c.startAt,
          log: log,
        ),
      ));

  /// [open] and [close] wait for frames, so the test must draw them.
  Future<Object?> run(WidgetTester tester, Future<void> Function() work) async {
    Object? error;
    var done = false;
    unawaited(() async {
      try {
        await work();
      } catch (e) {
        error = e;
      }
      done = true;
    }());
    for (var i = 0; i < 10 && !done; i++) {
      await tester.pump();
    }
    expect(done, isTrue);
    return error;
  }

  Future<Object?> open(WidgetTester tester, {String? view, String? id}) => run(
      tester,
      () => session.open(
          accountId: id, viewUid: view, returnTo: '/admin/users/s1?x=1'));

  group('switch', () {
    testWidgets('the admin\'s pages are gone before the Firebase changes',
        (tester) async {
      await pumpHost(tester);
      expect(await open(tester, view: 's1'), isNull);
      expect(log, [
        'admin built, preview false, start null',
        'start null s1',
        'sign in pw1',
        'admin gone, preview false, quiet true',
        's1 built, preview true, start /student',
      ]);
      expect(session.current!.label, '小明 (Budi) (HSK 3)');
      expect(session.current!.viewUid, 's1');
      expect(session.busy, isFalse);
      expect(LoadErrors.quiet, isFalse);
      await run(tester, session.close);
    });

    testWidgets('back: the preview is gone first, then its account closes',
        (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      log.clear();
      expect(await run(tester, session.close), isNull);
      expect(log, [
        's1 gone, preview true, quiet true',
        'admin built, preview false, start /admin/users/s1?x=1',
        'stop p1 session1',
        'sign out',
      ]);
      expect(session.current, isNull);
      expect(session.user, isNull);
      expect(session.takeEnd(), isNull);
      expect(LoadErrors.quiet, isFalse);
      // A second tap changes nothing.
      log.clear();
      await run(tester, session.close);
      expect(log, isEmpty);
    });

    testWidgets('back works when the server cannot be reached', (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      service.stopError = Exception('offline');
      expect(await run(tester, session.close), isNull);
      expect(find.text('admin'), findsOneWidget);
      expect(session.busy, isFalse);
    });

    testWidgets('a sample teacher starts on the teacher\'s app', (tester) async {
      service.kind = PreviewKind.teacher;
      await pumpHost(tester);
      await open(tester, id: 'p1');
      expect(session.startAt, '/teacher');
      expect(session.current!.isSample, isTrue);
      expect(session.current!.level, '');
      await run(tester, session.close);
    });

    testWidgets('a parent starts on the parent\'s app', (tester) async {
      service.kind = PreviewKind.parent;
      await pumpHost(tester);
      await open(tester, view: 'par1');
      expect(session.startAt, '/parent');
      expect(session.current!.isSample, isFalse);
      expect(session.current!.level, '');
      expect(PreviewKind.fromRole('preview_parent'), PreviewKind.parent);
      await run(tester, session.close);
    });

    testWidgets('opening again waits until the last one has closed',
        (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      service.stopGate = Completer();
      await run(tester, session.close);
      log.clear();
      var opened = false;
      unawaited(session
          .open(viewUid: 's1', returnTo: '/admin')
          .then((_) => opened = true));
      await tester.pump();
      await tester.pump();
      expect(log, isEmpty);
      service.stopGate!.complete();
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(opened, isTrue);
      expect(log.first, 'start null s1');
      await run(tester, session.close);
    });
  });

  group('the app was killed in a preview (Android keeps the sign-in)', () {
    Future<bool?> mark() async => (await SharedPreferences.getInstance())
        .getBool('preview_signed_in');

    testWidgets('the mark is on only while a preview is signed in',
        (tester) async {
      await pumpHost(tester);
      expect(await mark(), isNull);
      await open(tester, view: 's1');
      expect(await mark(), isTrue);
      await run(tester, session.close);
      await tester.pump();
      expect(await mark(), isNull);
    });

    testWidgets('the mark stays when the sign-out did not work',
        (tester) async {
      firebase.signOutError = Exception('no');
      await pumpHost(tester);
      await open(tester, view: 's1');
      await run(tester, session.close);
      await tester.pump();
      expect(await mark(), isTrue);
    });

    testWidgets('a normal start touches nothing', (tester) async {
      session.clearLeftover();
      await tester.pump();
      expect(log, isEmpty);
    });

    testWidgets('the next start signs it out; a new preview waits for it',
        (tester) async {
      SharedPreferences.setMockInitialValues({'preview_signed_in': true});
      firebase.leftoverGate = Completer();
      await pumpHost(tester);
      log.clear();
      session.clearLeftover();
      await tester.pump();
      expect(log, ['sign out leftover']);
      unawaited(session.open(viewUid: 's1', returnTo: '/admin'));
      await tester.pump();
      expect(log, ['sign out leftover']);
      firebase.leftoverGate!.complete();
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
      expect(log.take(3), ['sign out leftover', 'start null s1', 'sign in pw1']);
      await run(tester, session.close);
    });
  });

  group('cannot open', () {
    testWidgets('the server says no: the admin\'s page stays', (tester) async {
      service.startError = Exception('no');
      await pumpHost(tester);
      expect(await open(tester, view: 's1'), service.startError);
      expect(log, ['admin built, preview false, start null', 'start null s1']);
      expect(session.busy, isFalse);
      expect(session.current, isNull);
    });

    testWidgets('a refused sign-in is tried once more, then closed',
        (tester) async {
      firebase.failures = 2;
      await pumpHost(tester);
      expect(await open(tester, view: 's1'), isA<FirebaseAuthException>());
      expect(log.skip(1), [
        'start null s1',
        'sign in pw1',
        'start null s1',
        'sign in pw2',
        'stop p1 session2',
        'sign out',
      ]);
      expect(ActiveFirebase.isPreview, isFalse);
      expect(session.busy, isFalse);
      expect(find.text('admin'), findsOneWidget);
    });

    testWidgets('one refused sign-in: the second password opens it',
        (tester) async {
      firebase.failures = 1;
      await pumpHost(tester);
      expect(await open(tester, view: 's1'), isNull);
      expect(session.current, isNotNull);
      await run(tester, session.close);
      expect(log, contains('stop p1 session2'));
    });

    testWidgets('the admin signed out while it was opening', (tester) async {
      firebase.onSignIn = () => firebase.admin = null;
      await pumpHost(tester);
      expect(await open(tester, view: 's1'), isA<FirebaseAuthException>());
      expect(ActiveFirebase.isPreview, isFalse);
      expect(session.current, isNull);
    });
  });

  group('closes by itself', () {
    testWidgets('opened in another tab', (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      firebase.end.add(PreviewEnd.openedElsewhere);
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(find.text('admin'), findsOneWidget);
      expect(ActiveFirebase.isPreview, isFalse);
      expect(session.takeEnd(), PreviewEnd.openedElsewhere);
      expect(session.takeEnd(), isNull);
    });

    testWidgets('the rules refuse it', (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      firebase.end.addError(
          FirebaseException(plugin: 'x', code: 'permission-denied'));
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(session.takeEnd(), PreviewEnd.ended);
      expect(session.current, isNull);
    });

    testWidgets('the admin signed out in another tab', (tester) async {
      await pumpHost(tester);
      await open(tester, view: 's1');
      firebase.adminChanges.add('admin1');
      await tester.pump();
      expect(session.current, isNotNull);
      firebase.adminChanges.add(null);
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(ActiveFirebase.isPreview, isFalse);
      expect(session.current, isNull);
      expect(session.takeEnd(), PreviewEnd.ended);
      expect(log, contains('sign out'));
      expect(firebase.adminChanges.hasListener, isFalse);
    });

    testWidgets('after its time', (tester) async {
      service.lasts = const Duration(minutes: 10);
      await pumpHost(tester);
      await open(tester, view: 's1');
      await tester.pump(const Duration(minutes: 9));
      expect(session.current, isNotNull);
      await tester.pump(const Duration(minutes: 1, seconds: 1));
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(session.current, isNull);
      expect(session.takeEnd(), PreviewEnd.ended);
    });

    testWidgets('a device clock that is ahead does not close it at once',
        (tester) async {
      service.lasts = const Duration(hours: -1);
      await pumpHost(tester);
      await open(tester, view: 's1');
      await tester.pump(const Duration(minutes: 5));
      expect(session.current, isNotNull);
      await run(tester, session.close);
    });

    test('what the account\'s document says', () {
      final start = _start(1, PreviewKind.student, 's1',
          const Duration(hours: 4));
      final open = {
        'previewSession': 'session1',
        'previewUntil': Timestamp.fromDate(start.expiresAt),
      };
      expect(previewEndOf(open, start), isNull);
      expect(previewEndOf(null, start), PreviewEnd.ended);
      expect(previewEndOf({...open, 'previewSession': 'other'}, start),
          PreviewEnd.openedElsewhere);
      expect(previewEndOf({...open, 'previewUntil': Timestamp.now()}, start),
          PreviewEnd.ended);
    });
  });

  group('the preview\'s sign-in', () {
    AuthService auth({Future<void> Function()? leave, _Db? db}) => AuthService(
          auth: _NoAuth(),
          firestore: db ?? _Db(),
          previewUser: _student,
          leavePreview: leave,
        );

    test('shows the person, not the preview account', () async {
      final a = auth();
      await a.init();
      expect(a.appUser, _student);
      expect(a.isInitializing, isFalse);
      expect(a.isSignedIn, isTrue);
      expect(a.isLoggedIn, isTrue);
      expect(a.mustChangePassword, isFalse);
    });

    test('signing out is Back to admin', () async {
      var left = 0;
      final a = auth(leave: () async => left++);
      await a.init();
      await a.signOut();
      expect(left, 1);
      expect(a.appUser, _student);
    });

    test('a refresh keeps the shown role and writes nothing', () async {
      final db = _Db();
      final a = auth(db: db);
      await a.init();
      await a.refreshProfile();
      expect(db.read, 's1');
      expect(a.appUser!.isStudent, isTrue);
      expect(a.appUser!.level, 'HSK 4');
    });

    test('a profile that arrives after the switch is no error', () async {
      final a = auth();
      await a.init();
      a.dispose();
      await a.refreshProfile();
    });
  });

  group('back in the admin\'s own app', () {
    Future<AppUser> complete(AuthService a) => a.completeProfile(
        nameIndonesian: 'X',
        termSize: 8,
        linkCode: '',
        choice: const RegistrationChoice());

    test('starts with the profile from before, also without a connection',
        () async {
      final db = _Profiles()..offline = true;
      final a = AuthService(
          auth: _SignedIn('admin1'), firestore: db, knownUser: _admin);
      final started = a.init();
      expect(a.appUser, _admin);
      expect(a.isInitializing, isFalse);
      await started;
      expect(a.appUser, _admin);
    });

    test('reads it again, and drops an account that was switched off',
        () async {
      final db = _Profiles()..data = {'role': 'admin', 'name': 'New name'};
      final auth = _SignedIn('admin1');
      final a = AuthService(auth: auth, firestore: db, knownUser: _admin);
      await a.init();
      expect(a.appUser!.name, 'New name');
      db.data = {'role': 'admin', 'active': false};
      final b = AuthService(auth: auth, firestore: db, knownUser: _admin);
      await b.init();
      expect(b.appUser, isNull);
      expect(b.isSignedIn, isFalse);
    });

    test('never shows it to someone else', () async {
      final db = _Profiles()..data = {'role': 'student', 'name': 'Budi'};
      final a = AuthService(
          auth: _SignedIn('s9'), firestore: db, knownUser: _admin);
      final started = a.init();
      expect(a.appUser, isNull);
      expect(a.isInitializing, isTrue);
      await started;
      expect(a.appUser!.isStudent, isTrue);
    });

    test('complete profile never replaces a profile that exists', () async {
      final db = _Profiles()..offline = true;
      final a = AuthService(auth: _SignedIn('admin1'), firestore: db);
      await expectLater(a.init(), throwsA(isA<FirebaseException>()));
      expect(a.appUser, isNull);
      // Still no connection: an error, and nothing is queued.
      await expectLater(complete(a), throwsA(isA<FirebaseException>()));
      db
        ..offline = false
        ..data = {'role': 'admin', 'name': 'Admin'};
      expect((await complete(a)).isAdmin, isTrue);
      expect(a.appUser!.isAdmin, isTrue);
      expect(db.written, isNull);
    });

    test('complete profile still saves a missing one', () async {
      final db = _Profiles();
      final a = AuthService(auth: _SignedIn('s9'), firestore: db);
      await a.init();
      expect((await complete(a)).status, AppUser.statusPending);
      expect(db.written!['role'], 'student');
    });
  });

  test('app errors: named as preview, refusals left out', () {
    final denied = FirebaseException(plugin: 'x', code: 'permission-denied');
    expect(ErrorReporter.previewWhere(denied, 'load x'), 'load x');
    ActiveFirebase.use(_App());
    expect(ErrorReporter.previewWhere(denied, 'load x'), isNull);
    expect(ErrorReporter.previewWhere(StateError('x'), 'load x'),
        'preview load x');
    expect(ErrorReporter.previewWhere(StateError('x'), ''), 'preview');
  });

  group('the real session tree', () {
    Future<void> pumpApp(WidgetTester tester) async {
      final theme = ThemeController();
      addTearDown(theme.dispose);
      await initializeDateFormatting('id');
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<PreviewSession>.value(value: session),
          ChangeNotifierProvider(create: (_) => LocaleController()),
          ChangeNotifierProvider.value(value: theme),
          ChangeNotifierProvider(create: (_) => PushService()),
        ],
        // The admin's side needs a real Firebase; the preview's does not.
        child: SessionHost(
          controller: session,
          builder: (c) => c.user == null
              ? const Text('admin', textDirection: TextDirection.ltr)
              : AppSession(previewUser: c.user, startAt: '/privacy'),
        ),
      ));
    }

    testWidgets('its services and pages use the preview; the bar leads back',
        (tester) async {
      await pumpApp(tester);
      await open(tester, view: 's1');
      await tester.pump();
      final page = tester.element(find.byType(PrivacyPolicyPage));
      expect(page.read<AuthService>().appUser, _student);
      expect(page.read<FirestoreService>(), isNotNull);
      expect(LoadErrors.messengerKey, isNotNull);
      expect(
          find.text('Viewing as 小明 (Budi) (HSK 3). '
              'You can look, nothing is changed.'),
          findsOneWidget);
      await tester.tap(find.text('Back to admin'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(find.text('admin'), findsOneWidget);
      expect(find.byType(PrivacyPolicyPage), findsNothing);
      expect(LoadErrors.messengerKey, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the admin\'s app keeps its profile for the way back',
        (tester) async {
      // Stands in for the app's own Firebase, which cannot be read here: no
      // connection.
      ActiveFirebase.use(_App());
      final theme = ThemeController();
      addTearDown(theme.dispose);
      AppUser? kept;
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<PreviewSession>.value(value: session),
          ChangeNotifierProvider(create: (_) => LocaleController()),
          ChangeNotifierProvider.value(value: theme..setStyle(AppStyle.sepia)),
          ChangeNotifierProvider(create: (_) => PushService()),
        ],
        child: AppSession(
          startAt: '/privacy',
          auth: _SignedIn('admin1'),
          knownUser: _admin,
          keepUser: (user) => kept = user,
        ),
      ));
      await tester.pump();
      final page = tester.element(find.byType(PrivacyPolicyPage));
      expect(page.read<AuthService>().appUser, _admin);
      await tester.pumpWidget(const SizedBox());
      expect(kept, _admin);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a preview leaves no entries in the browser history',
        (tester) async {
      final replaced = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation, (call) async {
        if (call.method == 'routeInformationUpdated') {
          replaced.add((call.arguments as Map)['replace']);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.navigation, null));
      final auth = AuthService(
          auth: _NoAuth(), firestore: _Db(), previewUser: _student);
      Future<List<Object?>> visit({required bool preview}) async {
        replaced.clear();
        final router =
            AppRouter.create(auth, startAt: '/student', preview: preview);
        for (final tab in ['', '?tab=exercises', '?tab=classes']) {
          router.routeInformationProvider.routerReportsNewRouteInformation(
              RouteInformation(uri: Uri.parse('/student$tab'), state: tab));
        }
        await tester.pump();
        router.dispose();
        return [...replaced];
      }

      expect(await visit(preview: true), [true, true, true]);
      expect(await visit(preview: false), [true, false, false]);
    });

    testWidgets('the bar fits a small phone with big text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ChangeNotifierProvider<PreviewSession>(
        create: (_) => _Open(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(AppTextSize.bigger.scale)),
            child: PreviewBar(child: child!),
          ),
          home: const Scaffold(body: Text('page')),
        ),
      ));
      expect(
          find.text('Preview: Admin Student (HSK 3). Nothing is changed.'),
          findsOneWidget);
      expect(find.text('Back to admin').hitTestable(), findsOneWidget);
      expect(find.text('page').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a screen reader finds Back to admin above a page',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(ChangeNotifierProvider<PreviewSession>(
        create: (_) => _Open(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => PreviewBar(child: child!),
          home: const Scaffold(body: Text('page')),
        ),
      ));
      expect(find.semantics.byLabel('Back to admin'), findsOne);
      expect(find.semantics.byLabel('page'), findsOne);
      semantics.dispose();
    });

    testWidgets('the router keeps a preview inside the person\'s app',
        (tester) async {
      final auth = AuthService(
          auth: _NoAuth(), firestore: _Db(), previewUser: _student);
      await auth.init();
      late BuildContext context;
      await tester.pumpWidget(Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }));
      Future<String> go(GoRouter router, String to) async =>
          (await router.routeInformationParser
                  .parseRouteInformationWithDependencies(
                      RouteInformation(
                          uri: Uri.parse(to),
                          state: RouteInformationState<void>(
                              type: NavigatingType.go)),
                      context))
              .uri
              .path;
      final router =
          AppRouter.create(auth, startAt: '/student', preview: true);
      addTearDown(router.dispose);
      expect(router.routeInformationProvider.value.uri.path, '/student');
      for (final to in ['/', '/login', '/placement', '/admin/preview', '/teacher']) {
        expect(await go(router, to), '/student', reason: to);
      }
      final own = AppRouter.create(auth);
      addTearDown(own.dispose);
      expect(await go(own, '/placement'), '/placement');
    });
  });
}

const _student = AppUser(
  uid: 's1',
  email: 's1@test',
  name: 'Budi',
  nameChinese: '小明',
  role: 'student',
  level: 'HSK 3',
);

const _admin =
    AppUser(uid: 'admin1', email: 'a@test', name: 'Admin', role: 'admin');

/// The app's own sign-in.
class _SignedIn extends Fake implements FirebaseAuth {
  _SignedIn(String uid) : currentUser = _User(uid);
  @override
  User? currentUser;
  @override
  Future<void> signOut() async => currentUser = null;
}

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
  @override
  String? get email => '$uid@test';
}

/// One profile on the server; [data] null = there is none.
class _Profiles extends Fake implements FirebaseFirestore {
  bool offline = false;
  Map<String, dynamic>? data;
  Map<String, dynamic>? written;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _ProfileList(this);
}

// ignore: subtype_of_sealed_class
class _ProfileList extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _ProfileList(this.db);
  final _Profiles db;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _ProfileRef(db, path!);
}

// ignore: subtype_of_sealed_class
class _ProfileRef extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _ProfileRef(this.db, this.id);
  final _Profiles db;
  @override
  final String id;
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get(
      [GetOptions? options]) async {
    if (db.offline) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
    return _Profile(id, db.data);
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async =>
      db.written = data;
}

// ignore: subtype_of_sealed_class
class _Profile extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Profile(this.id, this._data);
  @override
  final String id;
  final Map<String, dynamic>? _data;
  @override
  bool get exists => _data != null;
  @override
  SnapshotMetadata get metadata => _FromServer();
  @override
  Map<String, dynamic>? data() => _data;
}

class _FromServer extends Fake implements SnapshotMetadata {
  @override
  bool get isFromCache => false;
}

class _Open extends PreviewSession {
  @override
  final current = PreviewInfo(
      kind: PreviewKind.student,
      name: 'Admin Student',
      level: 'HSK 3',
      expiresAt: DateTime(2026));
  @override
  bool get busy => false;
  @override
  Future<void> open(
      {String? accountId,
      String? viewUid,
      String? level,
      Map<String, String> childLevels = const {},
      required String returnTo}) async {}
  @override
  Future<void> close() async {}
  @override
  PreviewEnd? takeEnd() => null;
}

PreviewStart _start(int n, PreviewKind kind, String view, Duration lasts) =>
    PreviewStart(
      id: 'p1',
      email: 'p1@test',
      password: 'pw$n',
      session: 'session$n',
      expiresAt: DateTime.now().add(lasts),
      kind: kind,
      viewUid: view,
    );

class _Probe extends StatefulWidget {
  const _Probe({required this.name, required this.startAt, required this.log});
  final String name;
  final String? startAt;
  final List<String> log;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.log.add('${widget.name} built, preview ${ActiveFirebase.isPreview}, '
        'start ${widget.startAt}');
  }

  @override
  void dispose() {
    widget.log.add('${widget.name} gone, preview ${ActiveFirebase.isPreview}, '
        'quiet ${LoadErrors.quiet}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(widget.name, textDirection: TextDirection.ltr);
}

class _Service extends Fake implements PreviewService {
  _Service(this.log);
  final List<String> log;
  PreviewKind kind = PreviewKind.student;
  Duration lasts = const Duration(hours: 4);
  Object? startError;
  Object? stopError;
  Completer<void>? stopGate;
  int _count = 0;

  @override
  Future<PreviewStart> start(
      {String? accountId,
      String? viewUid,
      String? level,
      Map<String, String> childLevels = const {}}) async {
    log.add('start $accountId $viewUid');
    if (startError case final error?) throw error;
    return _start(++_count, kind, viewUid ?? '', lasts);
  }

  @override
  Future<void> stop({required String id, required String session}) async {
    log.add('stop $id $session');
    await stopGate?.future;
    if (stopError case final error?) throw error;
  }
}

class _Firebase extends Fake implements PreviewFirebase {
  _Firebase(this.log);
  final List<String> log;
  String? admin = 'admin1';
  int failures = 0;
  VoidCallback? onSignIn;
  var end = StreamController<PreviewEnd>.broadcast();
  final adminChanges = StreamController<String?>.broadcast();

  @override
  Stream<String?> get adminUidChanges => adminChanges.stream;

  @override
  String? get adminUid => admin;

  @override
  Future<({FirebaseApp app, AppUser user})> signIn(PreviewStart start) async {
    log.add('sign in ${start.password}');
    onSignIn?.call();
    if (failures-- > 0) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    return (app: _App(), user: _student);
  }

  @override
  Stream<PreviewEnd> watchEnd(PreviewStart start) => end.stream;

  @override
  Future<void> signOut() async {
    log.add('sign out');
    if (signOutError case final e?) throw e;
  }

  Object? signOutError;
  Completer<void>? leftoverGate;

  @override
  Future<void> signOutLeftover() async {
    log.add('sign out leftover');
    await leftoverGate?.future;
  }
}

class _App extends Fake implements FirebaseApp {
  @override
  String get name => 'preview';
  @override
  FirebaseOptions get options => const FirebaseOptions(
      apiKey: 'k', appId: 'a', messagingSenderId: 'm', projectId: 'p',
      storageBucket: 'b');
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The preview's sign-in must never be asked for anything here.
class _NoAuth extends Fake implements FirebaseAuth {}

class _Db extends Fake implements FirebaseFirestore {
  String? read;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Users(this);
}

// ignore: subtype_of_sealed_class
class _Users extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Users(this.db);
  final _Db db;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    db.read = path;
    return _Ref();
  }
}

// ignore: subtype_of_sealed_class
class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) async =>
      _Doc();
}

// ignore: subtype_of_sealed_class
class _Doc extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  @override
  String get id => 's1';
  @override
  bool get exists => true;
  @override
  Map<String, dynamic>? data() =>
      {'role': 'preview_student', 'name': 'Budi', 'level': 'hsk 4'};
}
