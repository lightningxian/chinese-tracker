import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/next_class.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/glance_line.dart';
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
        final next = nextClassOf(
          visits.where((v) => v.inClass),
          (v) => (date: v.sessionDate, start: v.startMinutes, end: v.endMinutes),
        );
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
              GlanceLine(
                icon: Icons.event_outlined,
                color: AppColors.teal,
                title: next == null
                    ? l.parentGlanceNoClass
                    : l.parentGlanceNextClass(
                        classDayLabel(l, next.sessionDate),
                        next.timeRangeLabel,
                      ),
                subtitle: next?.sessionTitle,
                actionLabel: next == null ? l.parentGlanceBook : null,
                onAction: next == null ? onOpenClasses : null,
              ),
              GlanceLine(
                icon: Icons.confirmation_number_outlined,
                color: left <= 2 ? AppColors.error : AppColors.navy,
                title: l.parentGlanceSessionsLeft(left),
              ),
              GlanceLine(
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
}
