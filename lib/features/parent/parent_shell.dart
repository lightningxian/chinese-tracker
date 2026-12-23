import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/utils/shell_tabs.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_shell.dart';
import '../../core/widgets/notification_sheet.dart';
import '../../l10n/l10n.dart';
import '../../models/app_notification.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import 'parent_exercise_results.dart';
import 'parent_overview_tab.dart';
import '../progress/student_progress_report_screen.dart';
import '../timetable/classes_tab.dart';
import 'parent_payments_tab.dart';
import 'parent_profile_tab.dart';
import '../announcements/announcements.dart';
import 'parent_glance_card.dart';
import '../../core/widgets/first_load.dart';

class ParentShell extends StatefulWidget {
  const ParentShell({super.key});

  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
  static const _tabs = ShellTabs.parent;

  /// The open tab; read from the address on every build.
  int _index = 0;
  String? _selectedChildId;
  Stream<List<AppNotification>>? _notices;
  Stream<List<AppUser>>? _children;
  String? _streamsFor;

  void _open(int index) => context.go(_tabs.location(index));

  // Built per frame so the labels follow the UI language.
  List<AppShellDestination> _destinations(AppLocalizations l) => [
        AppShellDestination(
          label: l.parentNavOverview,
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
        ),
        AppShellDestination(
          label: l.parentNavCalendar,
          icon: Icons.calendar_month_outlined,
          selectedIcon: Icons.calendar_month,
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
      role: AppConstants.roleParent,
      onSelectTab: _open,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final parent = auth.appUser;
    if (parent == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _index = _tabs.indexOf(GoRouterState.of(context).uri);
    final key = '${parent.uid}|${parent.studentIds.join(',')}';
    if (_streamsFor != key) {
      _streamsFor = key;
      final firestore = context.read<FirestoreService>();
      _notices = firestore.watchNotificationsForUser(parent);
      _children = firestore.watchUsersByIds(parent.studentIds);
    }

    return StreamBuilder<List<AppUser>>(
      stream: _children,
      builder: (context, childSnap) {
        final children = childSnap.data ?? [];
        final selectedChild = _resolveSelectedChild(children);

        return StreamBuilder<List<AppNotification>>(
          stream: _notices,
          builder: (context, notifSnap) {
            final notifications = notifSnap.data ?? [];
            final unread = notifications.where((n) => !n.read).length;

            final body = childSnap.firstLoad && parent.studentIds.isNotEmpty && _index != 3
                ? const Center(child: CircularProgressIndicator())
                : _buildBody(parent, children, selectedChild);
            final destinations = _destinations(context.l10n);

            return AppShellScaffold(
              title: destinations[_index].label,
              selectedIndex: _index,
              onSelectedIndexChanged: _open,
              destinations: destinations,
              userName: parent.name,
              roleLabel: context.l10n.adminUsersRoleParent,
              showNotificationBell: true,
              notificationCount: unread,
              onNotificationTap: () => _openNotifications(notifications),
              // A preview is left with Back to admin (owner 2026-12-22).
              onSignOut: ActiveFirebase.isPreview
                  ? null
                  : () => context.read<AuthService>().signOut(),
              body: body,
            );
          },
        );
      },
    );
  }

  AppUser? _resolveSelectedChild(List<AppUser> children) {
    if (children.isEmpty) return null;
    final match = children.where((c) => c.uid == _selectedChildId).toList();
    return match.isNotEmpty ? match.first : children.first;
  }

  Widget _buildBody(
    AppUser parent,
    List<AppUser> children,
    AppUser? child,
  ) {
    if (_index == 3) {
      return ParentProfileTab(parent: parent);
    }

    final l = context.l10n;
    if (child == null) {
      return EmptyState(
        icon: Icons.family_restroom_outlined,
        title: l.parentNoChildrenTitle,
        subtitle: l.parentNoChildrenSubtitle,
      );
    }

    final content = switch (_index) {
      // Build 4: the overview is the selected child's progress report.
      // UX review 2026-12-09: the at-a-glance card (next class, sessions
      // left, bills) comes first; the full report follows below it.
      0 => StudentProgressReport(
          key: ValueKey(child.uid),
          studentId: child.uid,
          exercises: ParentExerciseResults(childId: child.uid),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Owner 2026-11-23: announcements (closed days, news).
              const AnnouncementBanner(role: 'parent'),
              ParentGlanceCard(
                child: child,
                onOpenClasses: () => _open(1),
                onOpenPayments: () => _open(2),
              ),
            ],
          ),
        ),
      // Build 6: the child's bookable sessions (the parent books for them).
      1 => ClassesTab(
          key: ValueKey('sessions_${child.uid}'),
          student: child,
          forChild: true,
        ),
      2 => ParentPaymentsTab(child: child),
      _ => ParentOverviewTab(child: child),
    };

    if (children.length <= 1) return content;

    // Multiple children — show a switcher above the tab content.
    return Column(
      children: [
        _ChildSwitcher(
          children: children,
          selectedId: child.uid,
          onChanged: (id) => setState(() => _selectedChildId = id),
        ),
        Expanded(child: content),
      ],
    );
  }
}

class _ChildSwitcher extends StatelessWidget {
  const _ChildSwitcher({
    required this.children,
    required this.selectedId,
    required this.onChanged,
  });

  final List<AppUser> children;
  final String selectedId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      color: AppColors.surface,
      child: DropdownButtonFormField<String>(
        initialValue: selectedId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: context.l10n.parentChildLabel,
          prefixIcon: const Icon(Icons.person_outline),
          isDense: true,
        ),
        items: [
          for (final c in children)
            DropdownMenuItem(
              value: c.uid,
              child: Text(c.displayNameIndonesian),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
