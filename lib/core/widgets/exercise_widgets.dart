import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../utils/exercise_utils.dart';
import '../utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_exercises.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../models/exercise_mistakes.dart';
import '../../models/exercise_result.dart';
import '../../models/student_assigned_exercise.dart';
import '../../services/firestore_service.dart';
import 'app_card.dart';
import 'exercise_results_list.dart';
import 'first_load.dart';
import 'responsive_card_grid.dart';
import 'status_pill.dart';

enum HomeworkStatus { pending, overdue, waiting, done }

/// [handedIn] without a [bestScore]: the answers wait for a teacher.
HomeworkStatus homeworkStatus({
  required int? bestScore,
  required bool handedIn,
  required bool isOverdue,
}) {
  if (bestScore != null) return HomeworkStatus.done;
  if (handedIn) return HomeworkStatus.waiting;
  if (isOverdue) return HomeworkStatus.overdue;
  return HomeworkStatus.pending;
}

/// "2 worksheets · 1 question" for a package, "7 questions" otherwise:
/// [Exercise.contentsLabel] in the UI language.
String exerciseContentsLabel(AppLocalizations l, Exercise exercise) {
  if (exercise.isPackage) {
    return [
      if (exercise.bankSheets.isNotEmpty)
        l.exerciseCardWorksheets(exercise.bankSheets.length),
      if (exercise.bankQuestionIds.isNotEmpty)
        l.bankTextQuestionCount(exercise.bankQuestionIds.length),
    ].join(' · ');
  }
  return l.bankTextQuestionCount(exercise.questions.length);
}

/// "Due 12 Nov 2026" / "Overdue · 12 Nov 2026": [ExerciseUtils.dueDateLabel]
/// in the UI language.
String exerciseDueDateLabel(
  AppLocalizations l,
  DateTime? dueDate, {
  required bool isOverdue,
}) {
  if (dueDate == null) return '';
  final date = ExerciseUtils.formatDueDate(dueDate);
  return isOverdue ? l.exerciseCardOverdueOn(date) : l.exerciseCardDue(date);
}

class HomeworkSummaryBar extends StatelessWidget {
  const HomeworkSummaryBar({
    super.key,
    required this.pending,
    required this.overdue,
    required this.done,
  });

  final int pending;
  final int overdue;
  final int done;

  @override
  Widget build(BuildContext context) {
    if (pending == 0 && overdue == 0 && done == 0) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (pending > 0)
            StatusPill(
              label: l.exerciseCardToDoCount(pending),
              color: AppColors.teal,
            ),
          if (overdue > 0)
            StatusPill(
              label: l.exerciseCardOverdueCount(overdue),
              color: AppColors.error,
            ),
          if (done > 0)
            StatusPill(
              label: l.exerciseCardDoneCount(done),
              color: AppColors.success,
            ),
        ],
      ),
    );
  }
}

/// One to three small stars for a score (see [ExerciseUtils.scoreStars]).
class ScoreStars extends StatelessWidget {
  const ScoreStars({super.key, required this.score, this.size = 14});

  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final stars = ExerciseUtils.scoreStars(score);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: i < stars ? AppColors.brandYellow : AppColors.border,
          ),
      ],
    );
  }
}

class AssignedExerciseCard extends StatelessWidget {
  const AssignedExerciseCard({
    super.key,
    required this.exercise,
    this.assignment,
    required this.bestScore,
    this.handedIn = false,
    this.attempts,
    this.latestResult,
    this.onTap,
    this.compact = false,
  });

  final Exercise exercise;
  final ExerciseAssignment? assignment;

  /// Best final score; null before the first one.
  final int? bestScore;

  /// There is an attempt, marked or not.
  final bool handedIn;
  final int? attempts;
  final ExerciseResult? latestResult;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = homeworkStatus(
      bestScore: bestScore,
      handedIn: handedIn,
      isOverdue: assignment?.isOverdue ?? false,
    );
    final overdue = status == HomeworkStatus.overdue;
    final open = overdue || status == HomeworkStatus.pending;
    final statusColor = switch (status) {
      HomeworkStatus.overdue => AppColors.error,
      HomeworkStatus.waiting => AppColors.chipAmberFg,
      HomeworkStatus.done => AppColors.success,
      HomeworkStatus.pending => AppColors.teal,
    };
    final statusIcon = switch (status) {
      HomeworkStatus.overdue => Icons.warning_amber_rounded,
      HomeworkStatus.waiting => Icons.hourglass_top_rounded,
      HomeworkStatus.done => Icons.check_circle_outline,
      HomeworkStatus.pending => Icons.fitness_center_outlined,
    };
    final trailingIcon =
        open ? Icons.play_arrow_rounded : Icons.chevron_right;

    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 16,
        vertical: compact ? 12 : 14,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(statusIcon, color: statusColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Beside the title when there is room, else under it: on a
                // narrow card the title broke inside a word (2026-12-14).
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        exercise.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: compact ? 15 : 16,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (bestScore != null) ...[
                            ScoreStars(score: bestScore!),
                            const SizedBox(width: 6),
                          ],
                          Flexible(child: _HomeworkStatusPill(status: status)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _categorySubtitle(l),
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (assignment?.dueDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    exerciseDueDateLabel(
                      l,
                      assignment!.dueDate,
                      isOverdue: overdue,
                    ),
                    style: TextStyle(
                      color: overdue
                          ? AppColors.error
                          : open
                              ? AppColors.teal
                              : AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            Icon(
              trailingIcon,
              color: open ? AppColors.navy : AppColors.textSecondary,
            ),
          ],
        ],
      ),
    );
  }

  String _categorySubtitle(AppLocalizations l) {
    final categoryParts = <String>[
      if (exercise.level != null) exercise.level!,
      exercise.skillCategory.localized(l),
    ];
    final progress = _subtitle(l);
    if (categoryParts.isEmpty) return progress;
    return '${categoryParts.join(' · ')} · $progress';
  }

  String _subtitle(AppLocalizations l) {
    if (bestScore == null && !handedIn) {
      return [
        exerciseContentsLabel(l, exercise),
        l.exerciseCardNotStarted,
      ].join(' · ');
    }

    final parts = <String>[
      if (attempts != null)
        l.exerciseCardAttempts(attempts!)
      else if (bestScore == null)
        exerciseContentsLabel(l, exercise),
      if (bestScore != null) l.exerciseCardBest(bestScore!),
      if (bestScore != null && attempts == null) l.exerciseCardTapToRetry,
    ];

    final submittedAt = latestResult?.submittedAt;
    if (submittedAt != null) {
      parts.add(l.exerciseCardLast(DateFormat('d MMM').format(submittedAt)));
    }

    return parts.join(' · ');
  }
}

class _HomeworkStatusPill extends StatelessWidget {
  const _HomeworkStatusPill({required this.status});

  final HomeworkStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (status == HomeworkStatus.waiting) return const WaitingForMarkingPill();
    final (label, color) = switch (status) {
      HomeworkStatus.pending => (l.exerciseCardStatusToDo, AppColors.teal),
      HomeworkStatus.overdue => (l.exerciseCardStatusOverdue, AppColors.error),
      _ => (l.exerciseCardStatusDone, AppColors.success),
    };
    return StatusPill(label: label, color: color);
  }
}

/// The student's assigned exercises on the staff student page. A card with
/// an attempt opens the review of the newest one.
class StudentPracticeResultsSection extends StatefulWidget {
  const StudentPracticeResultsSection({
    super.key,
    required this.studentId,
    required this.firestore,
    required this.onOpenResult,
  });

  final String studentId;
  final FirestoreService firestore;
  final void Function(String resultId) onOpenResult;

  @override
  State<StudentPracticeResultsSection> createState() =>
      _StudentPracticeResultsSectionState();
}

class _StudentPracticeResultsSectionState
    extends State<StudentPracticeResultsSection> {
  late final Stream<List<StudentAssignedExercise>> _assigned =
      widget.firestore.watchAssignedExercisesForStudent(widget.studentId);
  late final Stream<List<ExerciseResult>> _results =
      widget.firestore.watchStudentExerciseResults(widget.studentId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StudentAssignedExercise>>(
      stream: _assigned,
      builder: (context, assignedSnap) {
        return StreamBuilder<List<ExerciseResult>>(
          stream: _results,
          builder: (context, resultsSnap) {
            if (assignedSnap.firstLoad || resultsSnap.firstLoad) {
              return const Center(child: CircularProgressIndicator());
            }
            final error = assignedSnap.error ?? resultsSnap.error;
            if (error != null) {
              return AppCard(
                child: Text(
                  friendlyError(error),
                  style: TextStyle(color: AppColors.error),
                ),
              );
            }

            final results = resultsSnap.data ?? [];
            final done = ExerciseUtils.doneIds(results);
            final assigned = [...?assignedSnap.data]..sort(
                (a, b) => ExerciseUtils.compareAssigned(a, b, done: done),
              );
            if (assigned.isEmpty) {
              return EmptyState(
                icon: Icons.fitness_center_outlined,
                title: context.l10n.exerciseCardNoPracticeTitle,
                subtitle: context.l10n.exerciseCardNoPracticeSubtitle,
              );
            }

            final bestScores = ExerciseUtils.bestScores(results);
            final attemptCounts = ExerciseUtils.attemptCounts(results);
            final latestResults = ExerciseUtils.latestResults(results);

            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = ResponsiveCardGrid.columnCount(
                  constraints.maxWidth,
                  minCardWidth: 300,
                );
                final compact = columns > 1;

                return ResponsiveCardGrid(
                  width: constraints.maxWidth,
                  children: [
                    for (final item in assigned)
                      AssignedExerciseCard(
                        exercise: item.exercise,
                        assignment: item.assignment,
                        bestScore: bestScores[item.exercise.id],
                        handedIn: done.contains(item.exercise.id),
                        attempts: attemptCounts[item.exercise.id] ?? 0,
                        latestResult: latestResults[item.exercise.id],
                        compact: compact,
                        onTap: switch (latestResults[item.exercise.id]) {
                          final r? => () => widget.onOpenResult(r.id),
                          null => null,
                        },
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

/// The student's exercises as cards, the most urgent first.
class AssignedExerciseGrid extends StatelessWidget {
  const AssignedExerciseGrid({
    super.key,
    required this.width,
    required this.items,
    required this.results,
    required this.onOpen,
  });

  final double width;
  final List<StudentAssignedExercise> items;
  final List<ExerciseResult> results;
  final void Function(Exercise exercise) onOpen;

  @override
  Widget build(BuildContext context) {
    final bestScores = ExerciseUtils.bestScores(results);
    final done = ExerciseUtils.doneIds(results);
    final compact =
        ResponsiveCardGrid.columnCount(width, minCardWidth: 300) > 1;
    return ResponsiveCardGrid(
      width: width,
      children: [
        for (final item in items)
          AssignedExerciseCard(
            exercise: item.exercise,
            assignment: item.assignment,
            bestScore: bestScores[item.exercise.id],
            handedIn: done.contains(item.exercise.id),
            compact: compact,
            onTap: () => onOpen(item.exercise),
          ),
      ],
    );
  }
}

/// "My mistakes (12)" with how many come back today. Nothing on the list:
/// nothing on the page.
class MistakesCard extends StatelessWidget {
  const MistakesCard({
    super.key,
    required this.mistakes,
    required this.onPractise,
    this.today,
  });

  final ExerciseMistakes mistakes;
  final VoidCallback onPractise;

  /// `yyyyMMdd`; today in Jakarta when null.
  final String? today;

  @override
  Widget build(BuildContext context) {
    if (mistakes.total == 0) return const SizedBox.shrink();
    final l = context.l10n;
    final day = today ?? ExerciseMistakes.dayKey();
    final due = mistakes.dueCount(day);
    final next = mistakes.nextDue(day);
    return AppCard(
      onTap: due > 0 ? onPractise : null,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.teal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.replay_rounded, color: AppColors.teal, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.mistakesCardTitle(mistakes.total),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  next == null
                      ? l.mistakesDueToday(due)
                      : l.mistakesNextDue(AppDates.dayWithWeekday(next)),
                  style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          if (due > 0) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onPractise,
              child: Text(l.mistakesPractise),
            ),
          ],
        ],
      ),
    );
  }
}
