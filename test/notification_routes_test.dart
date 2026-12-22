import 'package:chinese_tracker/core/utils/notification_routes.dart';
import 'package:chinese_tracker/models/app_notification.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 2B: promotion notices and test notices open the right place.
AppNotification _n(String kind, String role, [String? route]) => AppNotification(
      id: 'n',
      kind: NotificationKind.fromValue(kind),
      title: 't',
      body: 'b',
      forRole: role,
      targetRoute: route,
    );

void main() {
  test('admins open the Promotion screen, not the Classes tab', () {
    final n = _n('promotion', 'admin', '/admin/tests/promotion');
    expect(n.kind, NotificationKind.promotion);
    expect(NotificationRoutes.tabFor(n, role: 'admin'), isNull);
    expect(NotificationRoutes.pathFor(n, role: 'admin'), '/admin/tests/promotion');
  });

  test('students open the Tests tab for a level up and for a marked test', () {
    expect(NotificationRoutes.tabFor(_n('promotion', 'student', '/student/tests'), role: 'student'),
        NotificationRoutes.studentTestsTab);
    expect(NotificationRoutes.tabFor(_n('grading', 'student', '/student/tests'), role: 'student'),
        NotificationRoutes.studentTestsTab);
    // A marked exercise still opens Progress.
    expect(NotificationRoutes.tabFor(_n('grading', 'student', '/student'), role: 'student'), 3);
  });

  test('a parent opens the parent home', () {
    final n = _n('promotion', 'parent', '/parent');
    expect(NotificationRoutes.tabFor(n, role: 'parent'), isNull);
    expect(NotificationRoutes.pathFor(n, role: 'parent'), '/parent');
  });

  test('Build 3: a registration opens Approval for the admin, the home for the student', () {
    final admin = _n('registration', 'admin', '/admin/users/approval');
    expect(NotificationRoutes.tabFor(admin, role: 'admin'), isNull);
    expect(NotificationRoutes.pathFor(admin, role: 'admin'), '/admin/users/approval');
    final noRoute = _n('registration', 'admin');
    expect(NotificationRoutes.pathFor(noRoute, role: 'admin'), '/admin/users/approval');
    final student = _n('registration', 'student', '/student');
    expect(NotificationRoutes.tabFor(student, role: 'student'), isNull);
    expect(NotificationRoutes.pathFor(student, role: 'student'), '/student');
    // An old registration notice (no route) still opens the Users tab.
    expect(NotificationRoutes.tabFor(_n('registration', 'admin', '/admin'), role: 'admin'), 1);
  });

  test('Build 4: a progress warning opens Progress for the student, the report for staff', () {
    final student = _n('progress', 'student', '/student/progress');
    expect(student.kind, NotificationKind.progress);
    expect(NotificationRoutes.tabFor(student, role: 'student'), NotificationRoutes.studentProgressTab);
    final teacher = _n('progress', 'teacher', '/teacher/student/u1/progress');
    expect(NotificationRoutes.tabFor(teacher, role: 'teacher'), isNull);
    expect(NotificationRoutes.pathFor(teacher, role: 'teacher'), '/teacher/student/u1/progress');
    final admin = _n('progress', 'admin', '/admin/users/u1/progress');
    expect(NotificationRoutes.pathFor(admin, role: 'admin'), '/admin/users/u1/progress');
  });

  test('2026-12-22: a notice that names a page opens that page', () {
    void opensPage(String kind, String role, String route) {
      final n = _n(kind, role, route);
      expect(NotificationRoutes.tabFor(n, role: role), isNull, reason: route);
      expect(NotificationRoutes.pathFor(n, role: role), route);
    }

    opensPage('grading', 'student', '/student/exercise-result/r1');
    opensPage('grading', 'teacher', '/teacher/tests/marking');
    opensPage('homework', 'student', '/student/exercise/e1');
    opensPage('session', 'admin', '/admin/timetable');
    // Without a page the kind still decides.
    expect(NotificationRoutes.tabFor(_n('grading', 'teacher', '/teacher'), role: 'teacher'), 2);
    expect(NotificationRoutes.tabFor(_n('session', 'student', '/student'), role: 'student'), 1);
  });

  test('homework: one exercise opens it, several open the Exercises tab', () {
    final several = _n('homework', 'student', '/student?tab=exercises');
    expect(several.kind, NotificationKind.homework);
    expect(NotificationRoutes.tabFor(several, role: 'student'), 2);
    final bare = _n('homework', 'student');
    expect(NotificationRoutes.tabFor(bare, role: 'student'), 2);
    expect(NotificationRoutes.pathFor(bare, role: 'student'), '/student?tab=exercises');
  });
}
