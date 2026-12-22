import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/session/preview_session.dart';
import '../../core/utils/shell_tabs.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/exercise_authoring_platform.dart';
import '../../core/utils/shell_route_utils.dart';
import '../../core/widgets/app_shell.dart';
import '../../core/widgets/notification_sheet.dart';
import '../../l10n/l10n.dart';
import '../../models/app_notification.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../teacher/teacher_attendance_tab.dart';
import '../teacher/teacher_exercises_tab.dart';
import '../question_bank/question_bank_bulk_import.dart';
import '../tests/staff_tests_tab.dart';
import '../announcements/admin_news_tab.dart';
import 'admin_profile_tab.dart';
import 'admin_dashboard_tab.dart';
import 'admin_landing_tab.dart';
import 'admin_invoices_tab.dart';
import 'admin_reports_tab.dart';
import 'admin_users_tab.dart';
import 'admin_vouchers_tab.dart';
import 'admin_quick_find.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.child});

  final Widget child;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const _tabs = ShellTabs.admin;

  /// The line lit up in the menu; read from the address on every build.
  int _index = 0;
  Stream<List<AppNotification>>? _notices;
  String? _noticesFor;

  /// Pages of the menu that are pages of their own, not tabs.
  static const _routes = {
    3: '/admin/question-bank',
    ShellRouteUtils.adminTimetablePage: '/admin/timetable',
    ShellRouteUtils.adminPriceListPage: '/admin/price-list',
    ShellRouteUtils.adminSettingsPage: '/admin/settings',
    ShellRouteUtils.adminApprovalPage: '/admin/users/approval',
    ShellRouteUtils.adminPromotionPage: '/admin/tests/promotion',
    ShellRouteUtils.adminLiveClassesPage: '/admin/classes-now',
    ShellRouteUtils.adminQuizPage: '/admin/quiz-words',
    ShellRouteUtils.adminPreviewPage: '/admin/preview',
  };

  /// Review 2026-12-14: the menu in groups, by what the admin is doing.
  static List<AppMenuEntry> _menu(AppLocalizations l) => [
        const AppMenuEntry.page(0),
        AppMenuEntry.group(
          label: l.navGroupPeople,
          icon: Icons.people_outline,
          pages: const [
            1,
            ShellRouteUtils.adminApprovalPage,
            ShellRouteUtils.adminPromotionPage,
            ShellRouteUtils.adminPreviewPage,
          ],
        ),
        AppMenuEntry.group(
          label: l.navGroupClasses,
          icon: Icons.event_outlined,
          pages: const [
            ShellRouteUtils.adminLiveClassesPage,
            4,
            ShellRouteUtils.adminTimetablePage,
          ],
        ),
        AppMenuEntry.group(
          label: l.navGroupLearning,
          icon: Icons.menu_book_outlined,
          pages: const [2, 3, ShellRouteUtils.adminQuizPage, 8],
        ),
        AppMenuEntry.group(
          label: l.navGroupMoney,
          icon: Icons.payments_outlined,
          pages: const [5, 6, ShellRouteUtils.adminPriceListPage, 7],
        ),
        AppMenuEntry.group(
          label: l.navGroupWebsite,
          icon: Icons.campaign_outlined,
          pages: const [9, 10],
        ),
        const AppMenuEntry.page(ShellRouteUtils.adminSettingsPage),
        const AppMenuEntry.page(ShellRouteUtils.adminAccountTab),
      ];

  @override
  void initState() {
    super.initState();
    _tabs.openLaunchTab(context);
    // Here and not on the Preview page: a preview closes to the page it was
    // opened from, which may be a student's profile (owner 2026-12-22).
    WidgetsBinding.instance.addPostFrameCallback((_) => _sayPreviewEnd());
  }

  void _sayPreviewEnd() {
    if (!mounted) return;
    final l = context.l10n;
    final text = switch (context.read<PreviewSession?>()?.takeEnd()) {
      PreviewEnd.ended => l.previewEnded,
      PreviewEnd.openedElsewhere => l.previewOpenedElsewhere,
      null => null,
    };
    if (text == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 8)),
    );
  }

  /// Sidebar entries; built per locale so the labels follow the UI language.
  List<AppShellDestination> _destinations(AppLocalizations l) => [
        AppShellDestination(
          label: l.adminShellNavDashboard,
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
        ),
        AppShellDestination(
          label: l.adminShellNavUsers,
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
        ),
        AppShellDestination(
          label: l.adminShellNavExercises,
          icon: Icons.menu_book_outlined,
          selectedIcon: Icons.menu_book,
        ),
        AppShellDestination(
          label: l.adminShellNavQuestionBank,
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
        ),
        AppShellDestination(
          label: l.adminNavCalendar,
          icon: Icons.event_outlined,
          selectedIcon: Icons.event,
        ),
        AppShellDestination(
          label: l.adminShellNavVouchers,
          icon: Icons.confirmation_number_outlined,
          selectedIcon: Icons.confirmation_number,
        ),
        AppShellDestination(
          label: l.navPayments,
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
        AppShellDestination(
          label: l.adminShellNavReports,
          icon: Icons.bar_chart_outlined,
          selectedIcon: Icons.bar_chart,
        ),
        AppShellDestination(
          label: l.testsTitle,
          icon: Icons.timer_outlined,
          selectedIcon: Icons.timer,
        ),
        // Owner 2026-11-24: announcements for everyone.
        AppShellDestination(
          label: l.newsTitle,
          icon: Icons.campaign_outlined,
          selectedIcon: Icons.campaign,
        ),
        // Owner 2026-12-04: the public front page in its own place.
        AppShellDestination(
          label: l.adminShellNavLanding,
          icon: Icons.web_outlined,
          selectedIcon: Icons.web,
        ),
        AppShellDestination(
          label: l.adminShellNavAccount,
          icon: Icons.manage_accounts_outlined,
          selectedIcon: Icons.manage_accounts,
        ),
        AppShellDestination(
          label: l.timetableTitle,
          icon: Icons.calendar_view_week_outlined,
          selectedIcon: Icons.calendar_view_week,
        ),
        AppShellDestination(
          label: l.adminPriceTitle,
          icon: Icons.sell_outlined,
          selectedIcon: Icons.sell,
        ),
        AppShellDestination(
          label: l.orgSettingsTitle,
          icon: Icons.settings_outlined,
          selectedIcon: Icons.settings,
        ),
        AppShellDestination(
          label: l.adminNavApprovals,
          icon: Icons.how_to_reg_outlined,
          selectedIcon: Icons.how_to_reg,
        ),
        AppShellDestination(
          label: l.promotionTitle,
          icon: Icons.trending_up_outlined,
          selectedIcon: Icons.trending_up,
        ),
        // Owner 2026-12-16: classes running now and those to conclude.
        AppShellDestination(
          label: l.liveClassesTitle,
          icon: Icons.co_present_outlined,
          selectedIcon: Icons.co_present,
        ),
        // Owner 2026-12-21: the Quiz's words and rules.
        AppShellDestination(
          label: l.quizEdTitle,
          icon: Icons.extension_outlined,
          selectedIcon: Icons.extension,
        ),
        // Owner 2026-12-22: the app as a student or a teacher sees it.
        AppShellDestination(
          label: l.previewTitle,
          icon: Icons.visibility_outlined,
          selectedIcon: Icons.visibility,
        ),
      ];

  static String _locationOf(int index) => _routes[index] ?? _tabs.location(index);

  void _switchTab(int index) => context.go(_locationOf(index));

  /// Upload a worksheet: the scanner detects the type and answers, the
  /// sheet goes into the question bank, and a new exercise opens with that
  /// worksheet already in it. Exercises hold no questions of their own.
  Future<void> _scanAndOpenForm(BuildContext context) async {
    final user = context.read<AuthService>().appUser;
    if (user == null) return;
    final sheets = await runQuestionBankWorksheetImport(
      context,
      ownerId: AppConstants.contentTeacherId(user),
    );
    if (sheets == null || sheets.isEmpty || !context.mounted) return;
    context.push('/admin/exercise/new', extra: sheets);
  }

  Widget? _topBarAction(BuildContext context) {
    if (!ShellRouteUtils.isAdminRoot(GoRouterState.of(context).uri.path)) {
      return null;
    }

    final l = context.l10n;
    final canManageExercises = ExerciseAuthoringPlatform.canManageBank(
      context.read<AuthService>().appUser,
    );

    return switch (_index) {
      2 when canManageExercises => FilledButton.icon(
          onPressed: () => _scanAndOpenForm(context),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.navy,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          icon: const Icon(Icons.document_scanner_outlined, size: 16),
          label: Text(l.adminShellScanWorksheet),
        ),
      // Classes: the timetable is in the menu, and "New class this day" is
      // on the page itself (review 2026-12-14: no button twice).
      5 => FilledButton.icon(
          onPressed: () => context.push('/admin/vouchers/new'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.navy,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          icon: const Icon(Icons.add, size: 16),
          label: Text(l.adminVouchersNewVoucher),
        ),
      _ => null,
    };
  }

  void _openNotifications(List<AppNotification> notifications) {
    showNotificationsSheet(
      context: context,
      notifications: notifications,
      role: AppConstants.roleAdmin,
      onSelectTab: _switchTab,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.appUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final path = GoRouterState.of(context).uri.path;
    final nested = ShellRouteUtils.isAdminNested(path);
    _index = nested
        ? ShellRouteUtils.adminTabIndexForLocation(path) ?? _index
        : _tabs.indexOf(GoRouterState.of(context).uri);
    // A page of the menu has no arrow back, unless another page opened it.
    final showBack = nested &&
        (!_routes.containsValue(path) || ShellTabs.openedFromPage(context));

    if (_noticesFor != user.uid) {
      _noticesFor = user.uid;
      _notices = context.read<FirestoreService>().watchNotificationsForUser(user);
    }
    final l = context.l10n;
    final destinations = _destinations(l);

    return StreamBuilder<List<AppNotification>>(
      stream: _notices,
      builder: (context, notifSnap) {
        final notifications = notifSnap.data ?? [];
        final unread = notifications.where((n) => !n.read).length;

        final tabs = <WidgetBuilder>[
          (_) => AdminDashboardTab(onSwitchTab: _switchTab),
          (_) => const AdminUsersTab(),
          (_) => const TeacherExercisesTab(),
          // Question bank is a page of its own (_routes).
          (_) => const SizedBox.shrink(),
          (_) => const TeacherAttendanceTab(),
          (_) => const AdminVouchersTab(),
          (_) => const AdminInvoicesTab(),
          (_) => const AdminReportsTab(),
          (_) => StaffTestsTab(user: user),
          (_) => const AdminNewsTab(),
          (_) => const AdminLandingTab(),
          (_) => AdminProfileTab(user: user),
        ];

        final title = nested
            ? ShellRouteUtils.adminTitleForLocation(l, path)
            : destinations[_index].label;

        final canManageExercises = ExerciseAuthoringPlatform.canManageBank(
          user,
        );

        return AppShellScaffold(
          mobileBar: const [0, 1, 4, 6],
          menu: _menu(l),
          onSearch: () => showQuickFind(context),
          title: title,
          selectedIndex: _index,
          onSelectedIndexChanged: _switchTab,
          destinations: destinations,
          userName: user.name,
          roleLabel: l.adminUsersRoleAdmin,
          topBarAction: _topBarAction(context),
          onBack: showBack
              ? () => shellBack(context, tabs: _tabs, fallback: _locationOf(_index))
              : null,
          figmaMobileAppBar: true,
          showNotificationBell: true,
          notificationCount: unread,
          onNotificationTap: () => _openNotifications(notifications),
          fabLabel: nested
              ? null
              : switch (_index) {
                  2 when canManageExercises => l.adminShellScanWorksheet,
                  _ => null,
                },
          onFabPressed: nested
              ? null
              : switch (_index) {
                  2 when canManageExercises => () => _scanAndOpenForm(context),
                  _ => null,
                },
          onSignOut: () => context.read<AuthService>().signOut(),
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Shell navigator must stay mounted so push() to sub-routes works.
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
