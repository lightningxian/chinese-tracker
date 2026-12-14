import 'package:chinese_tracker/core/utils/shell_tabs.dart';
import 'package:chinese_tracker/core/widgets/app_shell.dart';
import 'package:chinese_tracker/core/widgets/theme_toggle.dart';
import 'package:chinese_tracker/features/admin/admin_quick_find.dart';
import 'package:chinese_tracker/l10n/l10n.dart';
import 'package:chinese_tracker/services/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Review 2026-12-14: every tab has its own address, the menu may be in
// groups, and a tab is built only when it is opened.

const _tabs = ShellTabs('/admin', ['dashboard', 'users', 'classes', 'payments', 'news', 'account']);

class _Shell extends StatelessWidget {
  const _Shell({required this.built});
  final List<int> built;

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexOf(GoRouterState.of(context).uri);
    return AppShellScaffold(
      title: 'T',
      selectedIndex: index,
      onSelectedIndexChanged: (i) => context.go(_tabs.location(i)),
      destinations: [
        for (final s in _tabs.slugs)
          AppShellDestination(label: s, icon: Icons.circle_outlined, selectedIcon: Icons.circle),
      ],
      menu: const [
        AppMenuEntry.page(0),
        AppMenuEntry.group(label: 'People', icon: Icons.people, pages: [1]),
        AppMenuEntry.group(label: 'Money', icon: Icons.payments, pages: [3, 4]),
        AppMenuEntry.page(2),
        AppMenuEntry.page(5),
      ],
      userName: 'Wi Ka',
      roleLabel: 'Admin',
      body: LazyTabStack(index: index, builders: [
        for (var i = 0; i < _tabs.slugs.length; i++)
          (_) {
            if (!built.contains(i)) built.add(i);
            return Text('page $i');
          },
      ]),
    );
  }
}

Future<(GoRouter, List<int>)> _pump(WidgetTester tester, Size size, [String at = '/admin']) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final built = <int>[];
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(path: '/admin', builder: (_, __) => _Shell(built: built)),
  ]);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(ChangeNotifierProvider(
    create: (_) => ThemeController(),
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  ));
  await tester.pump();
  return (router, built);
}

void main() {
  test('a tab and its address', () {
    const t = ShellTabs.student;
    expect(t.location(0), '/student');
    expect(t.location(2), '/student?tab=exercises');
    expect(t.indexOf(Uri.parse('/student?tab=exercises')), 2);
    expect(t.indexOf(Uri.parse('/student')), 0);
    expect(t.indexOf(Uri.parse('/student?tab=nothing')), 0);
    expect(t.indexOf(Uri.parse('/student/exercise/x?tab=exercises')), 0);
    for (final s in [ShellTabs.admin, ShellTabs.teacher, ShellTabs.student, ShellTabs.parent]) {
      expect(s.slugs.toSet().length, s.slugs.length);
      for (var i = 0; i < s.slugs.length; i++) {
        expect(s.indexOf(Uri.parse(s.location(i))), i);
      }
    }
  });

  test('every page the search offers is an address of the admin', () {
    final l = lookupAppLocalizations(const Locale('en'));
    for (final p in quickFindPages(l)) {
      final uri = Uri.parse(p.path);
      expect(uri.path.startsWith('/admin'), isTrue, reason: p.path);
      final tab = uri.queryParameters['tab'];
      if (tab != null) expect(ShellTabs.admin.slugs, contains(tab));
    }
  });

  testWidgets('the sidebar opens one group at a time; tabs build when opened', (tester) async {
    final (router, built) = await _pump(tester, const Size(1366, 768));
    expect(tester.takeException(), isNull);
    expect(find.byType(AppearanceMenuButton), findsOneWidget);
    expect(built, [0]);
    expect(find.text('users'), findsNothing);
    await tester.tap(find.text('Money'));
    await tester.pumpAndSettle();
    expect(find.text('payments'), findsOneWidget);
    await tester.tap(find.text('payments'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.toString(), '/admin?tab=payments');
    expect(find.text('page 3'), findsOneWidget);
    expect(built, [0, 3]);
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();
    expect(find.text('users'), findsOneWidget);
    expect(find.text('payments'), findsNothing);
  });

  testWidgets('an address opens its tab; Back goes to the home tab first', (tester) async {
    final (router, _) = await _pump(tester, const Size(1366, 768), '/admin?tab=news');
    expect(find.text('page 4'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.toString(), '/admin');
    expect(find.text('page 0'), findsOneWidget);
  });

  testWidgets('a phone shows four pages and More, with the groups as headings', (tester) async {
    final (router, _) = await _pump(tester, const Size(375, 812));
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('news'), findsWidgets);
    expect(tester.takeException(), isNull);
    // The browser's Back changes the address: the sheet does not stay.
    router.go('/admin?tab=payments');
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('page 3'), findsOneWidget);
  });
}
