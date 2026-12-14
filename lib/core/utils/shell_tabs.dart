import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'launch_params.dart';

/// Review 2026-12-14: every tab has its own web address
/// (`/student?tab=exercises`), so the browser's Back goes to the previous
/// tab, Refresh stays where you are, and a page can be bookmarked. The tab
/// is read from the address; the shells keep no tab number of their own.
class ShellTabs {
  const ShellTabs(this.home, this.slugs);

  /// `/admin`, `/teacher`, `/student` or `/parent`.
  final String home;

  /// One name per tab, in the shell's tab order. The first is the home tab
  /// and has no `?tab=` in its address.
  final List<String> slugs;

  static const admin = ShellTabs('/admin', [
    'dashboard', 'users', 'exercises', 'question-bank', 'classes', //
    'vouchers', 'payments', 'reports', 'tests', 'news', 'landing', 'account',
  ]);
  static const teacher = ShellTabs('/teacher', [
    'today', 'students', 'exercises', 'classes', 'grades', 'tests', 'profile', //
  ]);
  static const student = ShellTabs('/student', [
    'home', 'classes', 'exercises', 'progress', 'tests', 'payments', 'profile', //
  ]);
  static const parent = ShellTabs('/parent', [
    'overview', 'classes', 'payments', 'profile', //
  ]);

  /// The address of tab [index].
  String location(int index) =>
      index <= 0 || index >= slugs.length ? home : '$home?tab=${slugs[index]}';

  /// The tab an address shows: 0 for the plain home, an unknown name or a
  /// page below the home.
  int indexOf(Uri uri) {
    if (uri.path != home) return 0;
    final i = slugs.indexOf(uri.queryParameters['tab'] ?? '');
    return i < 0 ? 0 : i;
  }

  /// Build 8: `?tab=N` at start-up (the screenshot runner) opens that tab.
  void openLaunchTab(BuildContext context) {
    final tab = LaunchParams.takeTab(slugs.length - 1);
    if (tab == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.go(location(tab));
    });
  }

  /// Whether the page on top was opened over another page (push), so Back
  /// returns there. False after a Refresh, a bookmark or a menu click.
  static bool openedFromPage(BuildContext context) {
    final config = GoRouter.of(context).routerDelegate.currentConfiguration;
    return config.isNotEmpty && config.last is ImperativeRouteMatch;
  }
}

/// The arrow in the top bar. Asks the page first, so an editor with unsaved
/// changes can say "Discard your changes?" (a plain pop skipped that).
/// A page opened by its address has no page behind it: show [fallback].
Future<void> shellBack(BuildContext context,
    {required ShellTabs tabs, required String fallback}) async {
  final opened = ShellTabs.openedFromPage(context);
  final delegate = GoRouter.of(context).routerDelegate;
  await delegate.popRoute();
  if (!opened &&
      context.mounted &&
      delegate.currentConfiguration.uri.path == tabs.home) {
    context.go(fallback);
  }
}

/// Keeps every tab that was opened alive, and builds a tab only when it is
/// opened for the first time. The old IndexedStack built all of them (and
/// started all their database reads) at sign-in.
class LazyTabStack extends StatefulWidget {
  const LazyTabStack({super.key, required this.index, required this.builders});

  final int index;
  final List<WidgetBuilder> builders;

  @override
  State<LazyTabStack> createState() => _LazyTabStackState();
}

class _LazyTabStackState extends State<LazyTabStack> {
  final _opened = <int>{};

  @override
  Widget build(BuildContext context) {
    _opened.add(widget.index);
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.builders.length; i++)
          _opened.contains(i)
              ? Builder(builder: widget.builders[i])
              : const SizedBox.shrink(),
      ],
    );
  }
}

/// Around a sheet or dialog that belongs to one page: the browser's Back (or
/// any other change of address) closes it, so it never stays over a page it
/// was not opened on.
class CloseOnAddressChange extends StatefulWidget {
  const CloseOnAddressChange({super.key, required this.child});

  final Widget child;

  @override
  State<CloseOnAddressChange> createState() => _CloseOnAddressChangeState();
}

class _CloseOnAddressChangeState extends State<CloseOnAddressChange> {
  GoRouterDelegate? _delegate;
  Uri? _opened;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_delegate != null) return;
    _delegate = GoRouter.maybeOf(context)?.routerDelegate;
    _opened = _delegate?.currentConfiguration.uri;
    _delegate?.addListener(_check);
  }

  void _check() {
    if (!mounted || _delegate!.currentConfiguration.uri == _opened) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _delegate?.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
