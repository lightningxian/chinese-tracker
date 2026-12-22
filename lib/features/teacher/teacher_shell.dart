import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/utils/shell_route_utils.dart';
import '../../core/utils/shell_tabs.dart';
import '../../core/widgets/app_shell.dart';
import '../../core/widgets/notification_sheet.dart';
import '../../l10n/l10n.dart';
import '../../models/app_notification.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../tests/staff_tests_tab.dart';
import 'teacher_attendance_tab.dart';
import 'teacher_dashboard_tab.dart';
import 'teacher_exercises_tab.dart';
import 'teacher_grades_tab.dart';
import 'teacher_profile_tab.dart';
import 'teacher_students_tab.dart';
import '../../core/widgets/page_switch.dart';

class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key, required this.child});

  final Widget child;

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  static const _tabs = ShellTabs.teacher;
  static const _grades = 4;
  static const _tests = ShellRouteUtils.teacherTestsTab;

  /// The line lit up in the menu; read from the address on every build.
  int _index = 0;
  Stream<List<AppNotification>>? _notices;
  String? _noticesFor;

  /// Review 2026-12-14: the day first; Tests and Grades share one line.
  static const _menu = [
    AppMenuEntry.page(0),
    AppMenuEntry.page(3),
    AppMenuEntry.page(1),
    AppMenuEntry.page(2),
    AppMenuEntry.page(_tests, also: [_grades]),
    AppMenuEntry.page(6),
  ];

  @override
  void initState() {
    super.initState();
    _tabs.openLaunchTab(context);
  }

  static List<AppShellDestination> _destinations(AppLocalizations l) => [
        AppShellDestination(
          label: l.teacherShellNavDashboard,
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
        ),
        AppShellDestination(
          label: l.teacherShellNavStudents,
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
        ),
        AppShellDestination(
          label: l.teacherShellNavExercises,
          icon: Icons.fitness_center_outlined,
          selectedIcon: Icons.fitness_center,
        ),
        AppShellDestination(
          label: l.teacherShellNavClasses,
          icon: Icons.event_outlined,
          selectedIcon: Icons.event,
        ),
        AppShellDestination(
          label: l.teacherShellNavGrades,
          icon: Icons.grading_outlined,
          selectedIcon: Icons.grading,
        ),
        AppShellDestination(
          label: l.teacherNavTestsGrades,
          icon: Icons.timer_outlined,
          selectedIcon: Icons.timer,
        ),
        AppShellDestination(
          label: l.navProfile,
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
        ),
      ];

  void _switchTab(int index) => context.go(_tabs.location(index));

  void _openNotifications(List<AppNotification> notifications) {
    showNotificationsSheet(
      context: context,
      notifications: notifications,
      role: AppConstants.roleTeacher,
      onSelectTab: _switchTab,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final auth = context.watch<AuthService>();
    final user = auth.appUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final path = GoRouterState.of(context).uri.path;
    final nested = ShellRouteUtils.isTeacherNested(path);
    _index = nested
        ? ShellRouteUtils.teacherTabIndexForLocation(path) ?? _index
        : _tabs.indexOf(GoRouterState.of(context).uri);
    if (_noticesFor != user.uid) {
      _noticesFor = user.uid;
      _notices = context.read<FirestoreService>().watchNotificationsForUser(user);
    }

    Widget testsOrGrades(int page, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageSwitch(
              labels: {_tests: l.testsTitle, _grades: l.teacherShellNavGrades},
              selected: page,
              onChanged: _switchTab,
            ),
            Expanded(child: child),
          ],
        );
    final tabs = <WidgetBuilder>[
      (_) => const TeacherDashboardTab(),
      (_) => const TeacherStudentsTab(),
      (_) => const TeacherExercisesTab(),
      (_) => const TeacherAttendanceTab(),
      (_) => testsOrGrades(_grades, const TeacherGradesTab()),
      (_) => testsOrGrades(_tests, StaffTestsTab(user: user)),
      (_) => TeacherProfileTab(user: user),
    ];

    final destinations = _destinations(l);
    final title = nested
        ? ShellRouteUtils.teacherTitleForLocation(l, path)
        : destinations[_index == _grades ? _tests : _index].label;

    return StreamBuilder<List<AppNotification>>(
      stream: _notices,
      builder: (context, notifSnap) {
        final notifications = notifSnap.data ?? [];
        final unread = notifications.where((n) => !n.read).length;

        return AppShellScaffold(
          mobileBar: const [0, 3, 1, 2],
          menu: _menu,
          title: title,
          selectedIndex: _index,
          onSelectedIndexChanged: _switchTab,
          destinations: destinations,
          userName: user.name,
          roleLabel: context.l10n.adminUsersRoleTeacher,
          onBack: nested
              ? () => shellBack(context,
                  tabs: _tabs, fallback: _tabs.location(_index))
              : null,
          showNotificationBell: true,
          notificationCount: unread,
          onNotificationTap: () => _openNotifications(notifications),
          // A preview is left with Back to admin (owner 2026-12-22).
          onSignOut: ActiveFirebase.isPreview
              ? null
              : () => context.read<AuthService>().signOut(),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: widget.child),
              if (!nested)
                Positioned.fill(
                  child: LazyTabStack(index: _index, builders: tabs),
                ),
            ],
          ),
        );
      },
    );
  }
}
