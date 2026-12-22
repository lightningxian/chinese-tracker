import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_dates.dart';
import '../../../core/utils/exercise_utils.dart';
import '../../../core/utils/load_errors.dart';
import '../../../core/utils/next_class.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/first_load.dart';
import '../../../core/widgets/glance_line.dart';
import '../../../l10n/l10n.dart';
import '../../../models/attendance_record.dart';
import '../../../models/student_assigned_exercise.dart';

/// What a student does next, most urgent first.
enum TodayTask { overdue, dueSoon, mistakes, homework, quiz }

class TodayPlan {
  const TodayPlan(this.task, {this.homework, this.mistakesDue = 0});

  final TodayTask task;

  /// The exercise to open for [TodayTask.overdue], [TodayTask.dueSoon] and
  /// [TodayTask.homework].
  final StudentAssignedExercise? homework;
  final int mistakesDue;
}

/// Homework due in this many days or less goes before the mistakes.
const todayDueSoonDays = 3;

/// The one thing the Today card offers: overdue homework, homework due
/// within [todayDueSoonDays], the mistakes that come back today, other
/// homework, else the Quiz. [done] = the exercises already handed in.
TodayPlan todayPlan({
  required Iterable<StudentAssignedExercise> assigned,
  required Set<String> done,
  required int mistakesDue,
  DateTime? now,
}) {
  final open = [
    for (final a in assigned)
      if (!done.contains(a.exercise.id)) a,
  ]..sort((a, b) => ExerciseUtils.compareAssigned(a, b, done: done));
  final first = open.isEmpty ? null : open.first;
  final due = first?.assignment.dueDate;
  if (due != null) {
    final days = _daysUntil(due, now);
    if (days < 0) return TodayPlan(TodayTask.overdue, homework: first);
    if (days <= todayDueSoonDays) {
      return TodayPlan(TodayTask.dueSoon, homework: first);
    }
  }
  if (mistakesDue > 0) {
    return TodayPlan(TodayTask.mistakes, mistakesDue: mistakesDue);
  }
  if (first != null) return TodayPlan(TodayTask.homework, homework: first);
  return const TodayPlan(TodayTask.quiz);
}

/// Calendar days on this device, as the Overdue mark on the cards.
int _daysUntil(DateTime due, DateTime? now) {
  final n = now ?? DateTime.now();
  return DateTime.utc(due.year, due.month, due.day)
      .difference(DateTime.utc(n.year, n.month, n.day))
      .inDays;
}

/// The next class the student is on, booked or put on it by staff (which
/// leaves no `booked`), as on the parent's card. [over] = the sessions known
/// to be cancelled or done: a cancelled class leaves the record of a student
/// staff added as it was.
AttendanceRecord? nextBookedClass(
  Iterable<AttendanceRecord> visits, {
  Set<String> over = const {},
  DateTime? now,
}) =>
    nextClassOf(
      visits.where(
          (v) => v.inClass && !v.closed && !over.contains(v.sessionId)),
      (v) => (date: v.sessionDate, start: v.startMinutes, end: v.endMinutes),
      now: now,
    );

enum TodayClassState { loading, failed, ready }

/// Top of the student home: my next class, and one button for what to do
/// now ([todayPlan]).
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.classState,
    required this.nextClass,
    this.room = '',
    required this.plan,
    required this.onBookClass,
    required this.onOpenClass,
    required this.onStart,
    this.now,
  });

  final TodayClassState classState;

  /// Null = nothing booked (when [classState] is ready).
  final AttendanceRecord? nextClass;

  /// The room of [nextClass]; empty when it is not known.
  final String room;

  /// Null while the lists are on their way.
  final TodayPlan? plan;
  final VoidCallback? onBookClass;
  final void Function(AttendanceRecord visit) onOpenClass;
  final void Function(TodayPlan plan) onStart;
  final DateTime? now;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_classLine(context), _taskLine(context)],
        ),
      );

  static const _loadingLine = Padding(
    padding: EdgeInsets.symmetric(vertical: 6),
    child: LoadingBlock(height: 36),
  );

  Widget _classLine(BuildContext context) {
    final l = context.l10n;
    if (classState == TodayClassState.loading) return _loadingLine;
    final next = nextClass;
    if (next == null) {
      return GlanceLine(
        icon: Icons.event_outlined,
        color: AppColors.teal,
        title: classState == TodayClassState.failed
            ? friendlyError(null)
            : l.parentGlanceNoClass,
        actionLabel: l.classesBook,
        onAction: onBookClass,
      );
    }
    return GlanceLine(
      icon: Icons.event_outlined,
      color: AppColors.teal,
      title: l.parentGlanceNextClass(
        classDayLabel(l, next.sessionDate, now: now),
        next.timeRangeLabel,
      ),
      subtitle: [
        if (room.isNotEmpty) room,
        if (next.sessionTitle.isNotEmpty) next.sessionTitle,
      ].join(' · '),
      onTap: () => onOpenClass(next),
    );
  }

  Widget _taskLine(BuildContext context) {
    final l = context.l10n;
    final p = plan;
    if (p == null) return _loadingLine;
    final homework = p.homework;
    final (icon, color, title, subtitle, button) = switch (p.task) {
      TodayTask.overdue => (
          Icons.warning_amber_rounded,
          AppColors.error,
          l.todayHomeworkOverdue,
          homework?.exercise.title,
          l.exercisePlayStart,
        ),
      TodayTask.dueSoon => (
          Icons.fitness_center_outlined,
          AppColors.navy,
          l.todayHomeworkDue(_dueDay(l, homework?.assignment.dueDate)),
          homework?.exercise.title,
          l.exercisePlayStart,
        ),
      TodayTask.homework => (
          Icons.fitness_center_outlined,
          AppColors.navy,
          l.todayHomework,
          homework?.exercise.title,
          l.exercisePlayStart,
        ),
      TodayTask.mistakes => (
          Icons.replay_rounded,
          AppColors.teal,
          l.mistakesTitle,
          l.mistakesDueToday(p.mistakesDue),
          l.mistakesPractise,
        ),
      TodayTask.quiz => (
          Icons.videogame_asset_outlined,
          AppColors.chipAmberFg,
          l.todayQuizTitle,
          null,
          l.todayPlayQuiz,
        ),
    };
    return GlanceLine(
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      actionLabel: button,
      onAction: () => onStart(p),
      filledAction: true,
    );
  }

  String _dueDay(AppLocalizations l, DateTime? due) {
    if (due == null) return '';
    return switch (_daysUntil(due, now)) {
      0 => l.parentGlanceToday,
      1 => l.parentGlanceTomorrow,
      _ => AppDates.dayWithWeekday(due),
    };
  }
}
