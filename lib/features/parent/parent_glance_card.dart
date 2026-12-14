import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/paging/date_range.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/live_values.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/invoice.dart';
import '../../models/student_class_term.dart';
import '../../services/firestore_service.dart';
import '../../core/widgets/first_load.dart';

/// UX review 2026-12-09: what a parent opens the app for, above the full
/// report — the child's next class, sessions left, and any bill to pay.
class ParentGlanceCard extends StatelessWidget {
  const ParentGlanceCard({
    super.key,
    required this.child,
    required this.onOpenClasses,
    required this.onOpenPayments,
  });

  final AppUser child;
  final VoidCallback onOpenClasses;
  final VoidCallback onOpenPayments;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final firestore = context.read<FirestoreService>();
    return LiveValues(
      key: ValueKey('parent-glance-${child.uid}'),
      streams: {
        'visits': () => firestore.watchStudentAttendance(child.uid),
        'terms': () => firestore.watchStudentClassTerms(child.uid),
        'invoices': () => firestore.watchStudentInvoices(child.uid),
      },
      builder: (context, live) {
        // Review 2026-12-14: say nothing until the three lists are in.
        if (!live.has('visits') || !live.has('terms') || !live.has('invoices')) {
          return const LoadingBlock(height: 168);
        }
        final visits = live.get<List<AttendanceRecord>>('visits', const []);
        final terms = live.get<List<StudentClassTerm>>('terms', const []);
        final invoices = live.get<List<Invoice>>('invoices', const []);
        final next = _nextClass(visits);
        final left = firestore.totalRemainingClassSessions(terms);
        final unpaid = invoices.where((i) => i.isPending).toList();
        final unpaidTotal = unpaid.fold<int>(0, (sum, i) => sum + i.amount);
        final rp = NumberFormat.currency(
            locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

        return AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.parentGlanceTitle(child.displayNameIndonesian),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
              ),
              const SizedBox(height: 6),
              _Line(
                icon: Icons.event_outlined,
                color: AppColors.teal,
                title: next == null
                    ? l.parentGlanceNoClass
                    : l.parentGlanceNextClass(
                        _dayLabel(context, next.sessionDate),
                        next.timeRangeLabel,
                      ),
                subtitle: next?.sessionTitle,
                actionLabel: next == null ? l.parentGlanceBook : null,
                onAction: next == null ? onOpenClasses : null,
              ),
              _Line(
                icon: Icons.confirmation_number_outlined,
                color: left <= 2 ? AppColors.error : AppColors.navy,
                title: l.parentGlanceSessionsLeft(left),
              ),
              _Line(
                icon: Icons.receipt_long_outlined,
                color: unpaid.isEmpty ? AppColors.success : AppColors.error,
                title: unpaid.isEmpty
                    ? l.parentGlanceAllPaid
                    : l.parentGlanceUnpaid(
                        unpaid.length, rp.format(unpaidTotal)),
                actionLabel: unpaid.isEmpty ? null : l.parentGlancePay,
                onAction: unpaid.isEmpty ? null : onOpenPayments,
                filledAction: true,
              ),
            ],
          ),
        );
      },
    );
  }

  /// The child's next booked class that has not ended yet.
  static AttendanceRecord? _nextClass(List<AttendanceRecord> visits) {
    final today = DateRangeSel.isoDay(DateRangeSel.jakartaToday());
    final j = DateTime.now().toUtc().add(DateRangeSel.jakartaOffset);
    final nowMinutes = j.hour * 60 + j.minute;
    final coming = visits
        .where((v) =>
            v.inClass &&
            (v.sessionDate.compareTo(today) > 0 ||
                (v.sessionDate == today && v.endMinutes > nowMinutes)))
        .toList()
      ..sort((a, b) {
        final d = a.sessionDate.compareTo(b.sessionDate);
        return d != 0 ? d : a.startMinutes.compareTo(b.startMinutes);
      });
    return coming.isEmpty ? null : coming.first;
  }

  static String _dayLabel(BuildContext context, String iso) {
    final l = context.l10n;
    final today = DateRangeSel.jakartaToday();
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    if (DateRangeSel.isoDay(today) == iso) return l.parentGlanceToday;
    if (DateRangeSel.isoDay(today.add(const Duration(days: 1))) == iso) {
      return l.parentGlanceTomorrow;
    }
    return AppDates.dayWithWeekday(d);
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.filledAction = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool filledAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14.5)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12.5)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            filledAction
                ? FilledButton(onPressed: onAction, child: Text(actionLabel!))
                : OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
