import '../../models/app_notification.dart';
import '../constants/app_constants.dart';
import 'shell_tabs.dart';

/// Resolves where a notification should take the user.
abstract final class NotificationRoutes {
  /// Position of **Tests** in the student shell.
  static const studentTestsTab = 4;

  /// Position of **Progress** in the student shell.
  static const studentProgressTab = 3;

  static ShellTabs? _shellOf(String role) => switch (role) {
        AppConstants.roleAdmin => ShellTabs.admin,
        AppConstants.roleTeacher => ShellTabs.teacher,
        AppConstants.roleStudent => ShellTabs.student,
        AppConstants.roleParent => ShellTabs.parent,
        _ => null,
      };

  /// Prefer [AppNotification.targetRoute]; otherwise kind + role defaults.
  static String? pathFor(AppNotification notification, {required String role}) {
    final explicit = notification.targetRoute?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    return switch (notification.kind) {
      // Build 3: the admin opens the Approval list; the student the app.
      NotificationKind.registration => switch (role) {
          AppConstants.roleAdmin => '/admin/users/approval',
          AppConstants.roleStudent => '/student',
          _ => '/teacher',
        },
      NotificationKind.grading => role == AppConstants.roleStudent
          ? '/student'
          : role == AppConstants.roleAdmin
              ? '/admin'
              : '/teacher',
      NotificationKind.promotion => switch (role) {
          AppConstants.roleAdmin => '/admin/tests/promotion',
          AppConstants.roleStudent => '/student',
          AppConstants.roleParent => '/parent',
          _ => '/teacher',
        },
      // An announcement opens the home page, where its banner is.
      NotificationKind.announcement => '/$role',
      NotificationKind.system => '/admin/app-errors',
      NotificationKind.homework => role == AppConstants.roleStudent
          ? '/student?tab=exercises'
          : '/$role',
      NotificationKind.progress => switch (role) {
          AppConstants.roleAdmin => '/admin',
          AppConstants.roleStudent => '/student',
          _ => '/teacher',
        },
      NotificationKind.session ||
      NotificationKind.reminder =>
        role == AppConstants.roleStudent
            ? '/student'
            : role == AppConstants.roleAdmin
                ? '/admin'
                : '/teacher',
    };
  }

  /// Tab index inside the role shell (null = leave current tab).
  static int? tabFor(AppNotification notification, {required String role}) {
    // Test results, marking and promotions open the student's Tests tab
    // (the functions write `/student/tests`, which is a tab, not a route).
    if (role == AppConstants.roleStudent &&
        (notification.kind == NotificationKind.promotion ||
            notification.targetRoute?.trim() == '/student/tests')) {
      return studentTestsTab;
    }
    // Build 4: a progress warning opens the student's Progress tab; staff
    // open the student's report page (its own route).
    if (notification.kind == NotificationKind.announcement) return 0;
    if (notification.kind == NotificationKind.progress) {
      return role == AppConstants.roleStudent ? studentProgressTab : null;
    }
    // An address that names a page (a result, the marking queue, Approval)
    // or a tab opens just that; the kind decides only for a bare home.
    final shell = _shellOf(role);
    final uri = Uri.tryParse(notification.targetRoute?.trim() ?? '');
    if (shell != null && uri != null && uri.path.startsWith('/')) {
      if (uri.path != shell.home) return null;
      if (uri.queryParameters.containsKey('tab')) return shell.indexOf(uri);
    }
    if (notification.kind == NotificationKind.registration &&
        role == AppConstants.roleStudent) {
      return null;
    }
    return switch ((role, notification.kind)) {
      (AppConstants.roleAdmin, NotificationKind.registration) => 1, // Users
      (AppConstants.roleAdmin, NotificationKind.grading) => 2, // Exercises
      (AppConstants.roleAdmin, NotificationKind.session) => 4, // Classes
      (AppConstants.roleTeacher, NotificationKind.registration) =>
        1, // Students
      (AppConstants.roleTeacher, NotificationKind.grading) => 2, // Exercises
      (AppConstants.roleTeacher, NotificationKind.session) => 3, // Classes
      (AppConstants.roleStudent, NotificationKind.grading) => 3, // Progress
      (AppConstants.roleStudent, NotificationKind.session) => 1, // My Classes
      (AppConstants.roleStudent, NotificationKind.homework) => 2, // Exercises
      _ => null,
    };
  }
}
