import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/shell_tabs.dart';
import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/widgets/app_shell.dart';
import '../../core/widgets/notification_sheet.dart';
import '../../l10n/l10n.dart';
import '../../models/app_notification.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../tests/student_tests_tab.dart';
import 'student_home_tab.dart';
import 'student_lessons_tab.dart';
import 'student_my_classes_tab.dart';
import 'student_payments_tab.dart';
import 'student_progress_tab.dart';
import 'student_profile_tab.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({super.key});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  static const _tabs = ShellTabs.student;
  Stream<List<AppNotification>>? _notices;
  String? _noticesFor;

  void _open(int index) => context.go(_tabs.location(index));

  // Built per frame so the labels follow the UI language.
  List<AppShellDestination> _destinations(AppLocalizations l) => [
        AppShellDestination(
          label: l.studentNavHome,
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
        ),
        AppShellDestination(
          label: l.studentNavMyClasses,
          icon: Icons.event_available_outlined,
          selectedIcon: Icons.event_available,
        ),
        AppShellDestination(
          label: l.studentNavLessons,
          icon: Icons.menu_book_outlined,
          selectedIcon: Icons.menu_book,
        ),
        AppShellDestination(
          label: l.studentNavProgress,
          icon: Icons.trending_up_outlined,
          selectedIcon: Icons.trending_up,
        ),
        AppShellDestination(
          label: l.testsTitle,
          icon: Icons.timer_outlined,
          selectedIcon: Icons.timer,
        ),
        AppShellDestination(
          label: l.navPayments,
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
        AppShellDestination(
          label: l.navProfile,
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _tabs.openLaunchTab(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthService>().refreshProfile();
    });
  }

  void _openNotifications(List<AppNotification> notifications) {
    showNotificationsSheet(
      context: context,
      notifications: notifications,
      role: AppConstants.roleStudent,
      onSelectTab: _open,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.appUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final contentOwnerId = AppConstants.contentOwnerFor(user);
    if (_noticesFor != user.uid) {
      _noticesFor = user.uid;
      _notices = context.read<FirestoreService>().watchNotificationsForUser(user);
    }
    final index = _tabs.indexOf(GoRouterState.of(context).uri);
    final destinations = _destinations(context.l10n);

    final tabs = <WidgetBuilder>[
      (_) => StudentHomeTab(
            student: user,
            contentOwnerId: contentOwnerId,
            onOpenTab: _open,
          ),
      (_) => StudentMyClassesTab(student: user),
      (_) => StudentLessonsTab(contentOwnerId: contentOwnerId, student: user),
      (_) => StudentProgressTab(studentId: user.uid),
      (_) => StudentTestsTab(student: user),
      (_) => StudentPaymentsTab(student: user),
      (_) => StudentProfileTab(user: user),
    ];

    return StreamBuilder<List<AppNotification>>(
      stream: _notices,
      builder: (context, notifSnap) {
        final notifications = notifSnap.data ?? [];
        final unread = notifications.where((n) => !n.read).length;

        return AppShellScaffold(
          mobileBar: const [0, 1, 2, 3],
          title: destinations[index].label,
          selectedIndex: index,
          onSelectedIndexChanged: _open,
          destinations: destinations,
          userName: user.name,
          roleLabel: context.l10n.adminUsersRoleStudent,
          hskLevel: user.level,
          showNotificationBell: true,
          notificationCount: unread,
          onNotificationTap: () => _openNotifications(notifications),
          // A preview is left with Back to admin (owner 2026-12-22).
          onSignOut: ActiveFirebase.isPreview
              ? null
              : () => context.read<AuthService>().signOut(),
          body: LazyTabStack(index: index, builders: tabs),
        );
      },
    );
  }
}
