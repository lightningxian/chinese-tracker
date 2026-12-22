import '../../l10n/generated/app_localizations.dart';
import '../../l10n/labels_classes.dart';
import '../../l10n/labels_reports.dart';
import '../../models/admin_dashboard_stat_kind.dart';
import '../../models/teacher_dashboard_stat_kind.dart';

abstract final class ShellRouteUtils {
  static bool isAdminRoot(String location) => location == '/admin';

  static bool isAdminNested(String location) =>
      location.startsWith('/admin/') && location != '/admin';

  static bool isTeacherRoot(String location) => location == '/teacher';

  static bool isTeacherNested(String location) =>
      location.startsWith('/teacher/') && location != '/teacher';

  /// Sidebar position of **Tests** (before Account / Profile).
  static const adminTestsTab = 8;

  /// Sidebar position of **Account** (the profile tab).
  static const adminAccountTab = 11;

  // Review 2026-12-14: pages of the menu that are routes of their own.
  static const adminTimetablePage = 12;
  static const adminPriceListPage = 13;
  static const adminSettingsPage = 14;
  static const adminApprovalPage = 15;
  static const adminPromotionPage = 16;

  /// Owner 2026-12-16: Classes → Class (running now, to conclude).
  static const adminLiveClassesPage = 17;

  /// Owner 2026-12-21: Learning → Quiz words (the Quiz editor).
  static const adminQuizPage = 18;

  /// Owner 2026-12-22: People → Preview.
  static const adminPreviewPage = 19;
  static const teacherTestsTab = 5;

  static int? adminTabIndexForLocation(String location) {
    // First: test routes contain words other tabs match on.
    if (location.endsWith('/tests/promotion')) return adminPromotionPage;
    if (location.contains('/tests')) return adminTestsTab;
    if (location.contains('/dashboard/')) return 0;
    if (location.endsWith('/attention')) return 0;
    // 2026-12-11 (PLAN note 6): a sub-page lights up the line it belongs
    // to, not the tab that was open.
    if (location.endsWith('/timetable')) return adminTimetablePage;
    if (location.endsWith('/classes-now')) return adminLiveClassesPage;
    if (location.endsWith('/quiz-words')) return adminQuizPage;
    if (location == '/admin/preview') return adminPreviewPage;
    if (location.endsWith('/settings') ||
        location.endsWith('/audit-logs') ||
        location.endsWith('/app-errors') ||
        location.endsWith('/materials')) {
      return adminSettingsPage;
    }
    if (location.endsWith('/users/approval')) return adminApprovalPage;
    if (location.contains('/users')) return 1;
    if (location.contains('/exercise')) return 2;
    if (location.contains('/question-bank')) return 3;
    if (location.contains('/levels')) return 2;
    if (location.contains('/session')) return 4;
    if (location.contains('/vouchers')) return 5;
    if (location.contains('/price-list')) return adminPriceListPage;
    return null;
  }

  static int? teacherTabIndexForLocation(String location) {
    if (location.contains('/tests')) return teacherTestsTab;
    if (location.contains('/dashboard/')) return 0;
    if (location.contains('/student/')) return 1;
    if (location.contains('/exercise')) return 2;
    if (location.contains('/session')) return 3;
    if (location.contains('/calendar')) return 3;
    if (location.endsWith('/schedule')) return 3;
    if (location.contains('/grades')) return 4;
    if (location.contains('/question-bank')) return 2;
    if (location.contains('/levels')) return 2;
    return null;
  }

  /// Titles of the test routes, shared by admin and teacher.
  static String? testsTitleForLocation(AppLocalizations l, String location) {
    if (!location.contains('/tests/')) return null;
    if (location.contains('/tests/formats')) return l.testsFormatsTitle;
    if (location.endsWith('/tests/codes/new')) return l.testsNewCode;
    if (location.contains('/tests/codes/') && location.endsWith('/edit')) {
      return l.testsEditCode;
    }
    if (location.contains('/tests/codes')) return l.testsCodesTitle;
    if (location.contains('/tests/supervise/')) return l.testsSupervisionTitle;
    if (location.contains('/tests/marking')) return l.markingTitle;
    if (location.contains('/tests/promotion')) return l.promotionTitle;
    if (location.contains('/tests/leaderboard/')) return l.leaderboardShort;
    if (location.contains('/tests/results')) return l.testsResultsTitle;
    if (location.contains('/tests/result/')) return l.testsCardTitle;
    return l.testsTitle;
  }

  static String adminTitleForLocation(AppLocalizations l, String location) {
    final tests = testsTitleForLocation(l, location);
    if (tests != null) return tests;
    if (location.contains('/dashboard/stat/')) {
      final slug = location.split('/dashboard/stat/').last;
      final adminKind = AdminDashboardStatKind.fromRouteSlug(slug);
      if (adminKind != null) return adminKind.localizedTitle(l);
      final centreKind = TeacherDashboardStatKind.fromRouteSlug(slug);
      if (centreKind != null) return centreKind.localizedTitle(l);
    }
    if (location.endsWith('/progress')) return l.progressReportTitle;
    if (location.endsWith('/timetable')) return l.timetableTitle;
    if (location.endsWith('/classes-now')) return l.liveClassesTitle;
    if (location == '/admin/preview') return l.previewTitle;
    if (location.endsWith('/attention')) return l.dutyAttention;
    if (location.endsWith('/users/approval')) return l.approvalTitle;
    if (location.endsWith('/users/new')) return l.routeTitleNewUser;
    if (location.contains('/users/') && location.endsWith('/edit')) {
      return l.routeTitleEditUser;
    }
    // Owner 2026-11-24: every user has a profile page.
    if (location.contains('/users/')) return l.routeTitleProfile;
    if (location.endsWith('/vouchers/new')) return l.routeTitleNewVoucher;
    if (location.endsWith('/vouchers/sheet')) return l.termSheetTitle;
    if (location.contains('/vouchers/') && location.endsWith('/edit')) {
      return l.routeTitleEditVoucher;
    }
    // Owner 2026-12-11: one voucher's class history.
    if (location.contains('/vouchers/')) return l.routeTitleVoucher;
    if (location.endsWith('/exercise/new')) return l.routeTitleNewExercise;
    if (location.contains('/exercise/') && location.endsWith('/results')) {
      return l.routeTitleExerciseResults;
    }
    if (location.contains('/exercise-result/')) return l.routeTitleExerciseReview;
    if (location.endsWith('/explanations')) return l.routeTitleExplanations;
    if (location.contains('/exercise/') && location.endsWith('/edit')) {
      return l.routeTitleEditExercise;
    }
    if (location.endsWith('/session/new')) return l.routeTitleNewClass;
    if (location.contains('/session/') && location.endsWith('/edit')) {
      return l.routeTitleEditClass;
    }
    if (location.contains('/session/') && !location.endsWith('/edit')) {
      return l.routeTitleClassDetails;
    }
    if (location.endsWith('/question-bank')) return l.routeTitleQuestionBank;
    if (location.endsWith('/levels')) return l.routeTitleLevels;
    if (location.endsWith('/levels/new')) return l.routeTitleNewLevel;
    if (location.contains('/levels/') && location.endsWith('/edit')) {
      return l.routeTitleEditLevel;
    }
    if (location.contains('/quizzes')) return l.routeTitleQuizzes;
    if (location.endsWith('/settings')) return l.routeTitleSettings;
    if (location.endsWith('/price-list')) return l.routeTitlePriceList;
    if (location.endsWith('/audit-logs')) return l.routeTitleAuditLogs;
    if (location.endsWith('/app-errors')) return l.clientErrorsTitle;
    if (location.endsWith('/materials')) return l.routeTitleMaterials;
    return l.routeTitleAdmin;
  }

  static String teacherTitleForLocation(AppLocalizations l, String location) {
    final tests = testsTitleForLocation(l, location);
    if (tests != null) return tests;
    if (location.contains('/dashboard/stat/')) {
      final slug = location.split('/dashboard/stat/').last;
      final kind = TeacherDashboardStatKind.fromRouteSlug(slug);
      if (kind != null) return kind.localizedTitle(l);
    }
    if (location.endsWith('/progress')) return l.progressReportTitle;
    if (location.contains('/student/')) return l.routeTitleStudentProfile;
    if (location.endsWith('/exercise/new')) return l.routeTitleNewExercise;
    if (location.contains('/exercise/') && location.endsWith('/results')) {
      return l.routeTitleExerciseResults;
    }
    if (location.contains('/exercise-result/')) return l.routeTitleExerciseReview;
    if (location.endsWith('/explanations')) return l.routeTitleExplanations;
    if (location.contains('/exercise/') && location.endsWith('/edit')) {
      return l.routeTitleEditExercise;
    }
    if (location.endsWith('/session/new')) return l.routeTitleNewClass;
    if (location.contains('/session/') && location.endsWith('/edit')) {
      return l.routeTitleEditClass;
    }
    if (location.contains('/session/') && !location.endsWith('/edit')) {
      return l.routeTitleClassDetails;
    }
    if (location.endsWith('/calendar')) return l.routeTitleCalendar;
    if (location.endsWith('/schedule')) return l.scheduleTitle;
    if (location.endsWith('/grades')) return l.routeTitleGrades;
    if (location.endsWith('/question-bank')) return l.routeTitleQuestionBank;
    if (location.endsWith('/levels')) return l.routeTitleLevels;
    if (location.endsWith('/levels/new')) return l.routeTitleNewLevel;
    if (location.contains('/levels/') && location.endsWith('/edit')) {
      return l.routeTitleEditLevel;
    }
    if (location.contains('/quizzes')) return l.routeTitleQuizzes;
    if (location.endsWith('/materials')) return l.routeTitleMaterials;
    return l.routeTitleTeacher;
  }
}
