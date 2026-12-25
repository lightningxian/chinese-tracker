import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/app_notification.dart';
import '../../services/firestore_service.dart';
import '../session/active_firebase.dart';
import '../theme/app_theme.dart';
import '../utils/notification_routes.dart';

/// The picture of a notice's kind, with its name for screen readers.
(IconData, String) notificationKindLook(
        AppLocalizations l, NotificationKind kind) =>
    switch (kind) {
      NotificationKind.registration => (
          Icons.person_add_alt_outlined,
          l.notificationKindRegistration
        ),
      NotificationKind.session => (
          Icons.event_outlined,
          l.notificationKindSession
        ),
      NotificationKind.grading => (
          Icons.grading_outlined,
          l.notificationKindGrading
        ),
      NotificationKind.reminder => (
          Icons.alarm_outlined,
          l.notificationKindReminder
        ),
      NotificationKind.promotion => (
          Icons.trending_up,
          l.notificationKindPromotion
        ),
      NotificationKind.progress => (
          Icons.insights_outlined,
          l.notificationKindProgress
        ),
      NotificationKind.homework => (
          Icons.menu_book_outlined,
          l.notificationKindHomework
        ),
      NotificationKind.announcement => (
          Icons.campaign_outlined,
          l.notificationKindAnnouncement
        ),
      NotificationKind.system => (
          Icons.error_outline,
          l.notificationKindSystem
        ),
    };

Future<void> showNotificationsSheet({
  required BuildContext context,
  required List<AppNotification> notifications,
  required String role,
  void Function(int tabIndex)? onSelectTab,
}) {
  final firestore = context.read<FirestoreService>();

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ctx.l10n.notificationsTitle,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
            ),
            const SizedBox(height: 12),
            if (notifications.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  ctx.l10n.notificationsEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: notifications.take(12).length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = notifications[i];
                    final indonesian = ctx.l10n.localeName == 'id';
                    final (icon, kind) =
                        notificationKindLook(ctx.l10n, n.kind);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(icon,
                          size: 22,
                          color: AppColors.teal,
                          semanticLabel: kind),
                      minLeadingWidth: 24,
                      horizontalTitleGap: 12,
                      title: Text(
                        n.titleIn(indonesian: indonesian),
                        style: TextStyle(
                          fontWeight:
                              n.read ? FontWeight.w500 : FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(n.bodyIn(indonesian: indonesian)),
                      trailing: n.read
                          ? const Icon(Icons.chevron_right, size: 20)
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppColors.error,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.chevron_right, size: 20),
                              ],
                            ),
                      onTap: () async {
                        // A look does not count as reading: the person
                        // themselves still has to see it (owner 2026-12-22).
                        if (!n.read && !ActiveFirebase.isPreview) {
                          await firestore.markNotificationRead(n.id);
                        }
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();

                        final tab = NotificationRoutes.tabFor(n, role: role);
                        if (tab != null && onSelectTab != null) {
                          onSelectTab(tab);
                          return;
                        }

                        final path = NotificationRoutes.pathFor(n, role: role);
                        if (path != null && context.mounted) {
                          context.go(path);
                        }
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
