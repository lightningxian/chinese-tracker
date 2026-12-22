// Owner 2026-12-16: a running test part is not left by Back; signing out
// always works. Every page of the app goes through AppRouter.deferAll, which
// once dropped `onExit` (found 2026-12-22), so these tests go through it too.
import 'package:chinese_tracker/core/router/app_router.dart';
import 'package:chinese_tracker/core/router/leave_guard.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class _Auth extends ChangeNotifier implements AuthService {
  @override
  AppUser? get appUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A test screen: holds the guard while [running], as the real one does.
class _TestScreen extends StatefulWidget {
  const _TestScreen(this.at, this.running, this.onHeld);
  final String at;
  final ValueNotifier<bool> running;
  final VoidCallback onHeld;

  @override
  State<_TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<_TestScreen> {
  @override
  void dispose() {
    LeaveGuard.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.running,
        builder: (_, running, __) {
          running
              ? LeaveGuard.hold(this, widget.at, widget.onHeld)
              : LeaveGuard.release(this);
          return const Scaffold(body: Text('the test'));
        },
      );
}

void main() {
  late ValueNotifier<bool> running;
  late ValueNotifier<String?> sentTo;
  late int held;

  /// [sentTo] plays the account: where the app's own rules send a student who
  /// signed out (/login) or was switched off (/waiting).
  Future<GoRouter> open(WidgetTester tester) async {
    running = ValueNotifier(true);
    sentTo = ValueNotifier(null);
    held = 0;
    Widget page(String name) => Scaffold(body: Text(name));
    final router = GoRouter(
      initialLocation: '/student',
      refreshListenable: sentTo,
      redirect: (_, state) =>
          LeaveGuard.redirect(state.uri) ??
          (state.matchedLocation.startsWith('/student') ? sentTo.value : null),
      routes: AppRouter.deferAll([
        GoRoute(path: '/login', builder: (_, __) => page('sign in')),
        GoRoute(path: '/waiting', builder: (_, __) => page('waiting')),
        GoRoute(
          path: '/student',
          builder: (_, __) => page('home'),
          routes: [
            GoRoute(
              path: 'test',
              onExit: LeaveGuard.onExit,
              builder: (_, state) =>
                  _TestScreen('${state.uri}', running, () => held++),
            ),
          ],
        ),
      ], ''),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    router.push('/student/test?code=C1');
    await tester.pumpAndSettle();
    expect(find.text('the test'), findsOneWidget);
    return router;
  }

  testWidgets('the real router asks the guard on both test pages', (tester) async {
    late GoRouter router;
    await tester.pumpWidget(ChangeNotifierProvider<AuthService>(
      create: (_) => _Auth(),
      child: Builder(builder: (context) {
        router = AppRouter.create(context.read<AuthService>());
        return const SizedBox();
      }),
    ));
    final guarded = <String>[];
    void walk(List<RouteBase> routes, String parent) {
      for (final r in routes) {
        final path = r is! GoRoute
            ? parent
            : r.path.startsWith('/')
                ? r.path
                : '$parent/${r.path}';
        if (r is GoRoute && r.onExit != null) guarded.add(path);
        walk(r.routes, path);
      }
    }

    walk(router.configuration.routes, '');
    expect(guarded, unorderedEquals(['/student/test', '/placement/test']));
    router.dispose();
  });

  testWidgets('Back keeps a running test on screen and says why once', (tester) async {
    final router = await open(tester);
    // Android's back gesture.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('the test'), findsOneWidget);
    expect(held, 1);
    // The app's own back.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('the test'), findsOneWidget);
    expect(held, 2);
    // A move by address inside the student's area (the browser's Back): the
    // same screen stays, it is not opened again.
    final screen = tester.state(find.byType(_TestScreen));
    router.go('/student');
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_TestScreen)), same(screen));
    expect(held, 3);
  });

  testWidgets('a test that is not running is left as any page', (tester) async {
    await open(tester);
    running.value = false;
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(held, 0);
  });

  testWidgets('signing out leaves a running test', (tester) async {
    await open(tester);
    sentTo.value = '/login';
    await tester.pumpAndSettle();
    expect(find.text('sign in'), findsOneWidget);
    expect(find.text('the test'), findsNothing);
    expect(LeaveGuard.holding, isNull);
    expect(held, 0);
  });

  testWidgets('so does an account that is switched off, after a refused Back',
      (tester) async {
    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    sentTo.value = '/waiting';
    await tester.pumpAndSettle();
    expect(find.text('waiting'), findsOneWidget);
    expect(find.text('the test'), findsNothing);
  });

  testWidgets('a page opened over the test does not open the way out', (tester) async {
    final router = await open(tester);
    router.push('/login');
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('the test'), findsOneWidget);
    // The running test redraws every second (its clock).
    running
      ..value = false
      ..value = true;
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('the test'), findsOneWidget);
    expect(held, 1);
  });
}
