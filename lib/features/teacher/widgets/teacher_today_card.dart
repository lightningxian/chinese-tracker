import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/paging/date_range.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/l10n.dart';
import '../../../models/app_user.dart';
import '../../../models/class_session.dart';
import '../../../services/marking_service.dart';

/// UX review 2026-12-09: the teacher's home opens with the day's work —
/// today's classes (tap one to run it) and the answers waiting to be
/// marked — instead of three links that repeated the sidebar.
class TeacherTodayCard extends StatefulWidget {
  const TeacherTodayCard({
    super.key,
    required this.teacher,
    required this.sessions,
  });

  final AppUser teacher;
  final List<ClassSession> sessions;

  @override
  State<TeacherTodayCard> createState() => _TeacherTodayCardState();
}

class _TeacherTodayCardState extends State<TeacherTodayCard> {
  late Future<int> _toMark = MarkingService().openCount(widget.teacher);

  @override
  void didUpdateWidget(covariant TeacherTodayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teacher.uid != widget.teacher.uid) {
      _toMark = MarkingService().openCount(widget.teacher);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final today = DateRangeSel.isoDay(DateRangeSel.jakartaToday());
    final todays = widget.sessions
        .where((s) => s.sessionDate == today && !s.isCancelled)
        .toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.today_outlined, size: 20, color: AppColors.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.dashTodayTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                ),
              ),
              Text(
                l.dashClassesToday(todays.length),
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (todays.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l.teacherTodayNoClasses,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            for (final s in todays) _SessionRow(session: s),
          Divider(height: 16, color: AppColors.tableLine),
          FutureBuilder<int>(
            future: _toMark,
            builder: (context, snap) {
              final n = snap.data ?? 0;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.rate_review_outlined,
                  color: n > 0 ? AppColors.brandYellow : AppColors.textSecondary,
                ),
                title: Text(
                  snap.hasData ? l.teacherTodayToMark(n) : '…',
                  style: TextStyle(
                    fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                trailing: Icon(Icons.chevron_right,
                    color: AppColors.textSecondary),
                onTap: () async {
                  await context.push('/teacher/tests/marking');
                  if (mounted) {
                    setState(() =>
                        _toMark = MarkingService().openCount(widget.teacher));
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});

  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = session;
    final now = DateTime.now();
    final start = DateTime.tryParse(s.sessionDate)
        ?.add(Duration(minutes: s.startMinutes));
    final end = DateTime.tryParse(s.sessionDate)
        ?.add(Duration(minutes: s.endMinutes));
    final live = start != null &&
        end != null &&
        !now.isBefore(start) &&
        now.isBefore(end) &&
        !s.isClosedOrCancelled;
    final done = s.isClosedOrCancelled;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.push('/teacher/session/${s.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: live
                    ? AppColors.success
                    : done
                        ? AppColors.textSecondary.withValues(alpha: 0.4)
                        : AppColors.teal,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              child: Text(
                s.timeRangeLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.sessionTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    [
                      if ((s.room ?? '').isNotEmpty) s.room!,
                      l.teacherTodaySeats(s.bookedCount, s.capacity),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (live)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l.teacherTodayNow,
                  style: TextStyle(
                    color: AppColors.success,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
