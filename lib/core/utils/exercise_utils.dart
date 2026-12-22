import 'package:intl/intl.dart';

import '../../models/exercise_result.dart';
import '../../models/student_assigned_exercise.dart';

abstract final class ExerciseUtils {
  /// "04:32", or "1:04:32" past an hour. Null reads as "—".
  static String formatClock(int? seconds) {
    if (seconds == null || seconds < 0) return '—';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  /// Most recent attempt first; results without a date go last.
  static List<ExerciseResult> newestFirst(Iterable<ExerciseResult> results) {
    final sorted = results.toList()
      ..sort((a, b) {
        final aAt = a.submittedAt;
        final bAt = b.submittedAt;
        if (aAt == null && bAt == null) return 0;
        if (aAt == null) return 1;
        if (bAt == null) return -1;
        return bAt.compareTo(aAt);
      });
    return sorted;
  }

  /// Days in a row (ending today, or yesterday if nothing was done yet
  /// today) with at least one submitted exercise. 0 when the chain is broken.
  /// [playedAt]: other practice known to the screen, such as the last round
  /// of "My mistakes" (owner 2026-12-22: it is practice too).
  static int streakDays(
    Iterable<ExerciseResult> results, {
    Iterable<DateTime?> playedAt = const [],
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final days = <DateTime>{
      for (final at in [...results.map((r) => r.submittedAt), ...playedAt])
        if (at != null) DateTime(at.year, at.month, at.day),
    };
    var day = DateTime(today.year, today.month, today.day);
    if (!days.contains(day)) {
      day = DateTime(day.year, day.month, day.day - 1);
      if (!days.contains(day)) return 0;
    }
    var streak = 0;
    while (days.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  /// 3 stars from 90%, 2 from 70%, 1 for anything above 0.
  static int scoreStars(int score) => score >= 90
      ? 3
      : score >= 70
          ? 2
          : score > 0
              ? 1
              : 0;

  /// Attempt count, rounded average score and best score over [results]
  /// (average and best are null when there is no final score yet).
  static ({int attempts, int? average, int? best}) resultStats(
    Iterable<ExerciseResult> results,
  ) {
    final scores = [
      for (final r in results)
        if (!r.isPending) r.score,
    ];
    return (
      attempts: results.length,
      average: scores.isEmpty
          ? null
          : (scores.reduce((a, b) => a + b) / scores.length).round(),
      best: scores.isEmpty ? null : scores.reduce((a, b) => a > b ? a : b),
    );
  }

  /// The average the server gives counts every attempt of a range; this
  /// takes out the ones that still wait for a teacher ([waiting]).
  static int? averageWithoutWaiting({
    required int attempts,
    required double? average,
    required Iterable<ExerciseResult> waiting,
  }) {
    final marked = attempts - waiting.length;
    if (average == null || marked <= 0) return null;
    final sum = average * attempts - waiting.fold(0, (s, r) => s + r.score);
    return (sum / marked).round();
  }

  /// Best final score per exercise. An attempt whose answers wait for a
  /// teacher has no score yet; it does count as handed in, see [doneIds].
  static Map<String, int> bestScores(Iterable<ExerciseResult> results) =>
      _best(results, (r) => r.exerciseId);

  /// The exercises with an attempt, marked or not.
  static Set<String> doneIds(Iterable<ExerciseResult> results) =>
      {for (final r in results) r.exerciseId};

  static Map<String, int> _best(
    Iterable<ExerciseResult> results,
    String Function(ExerciseResult) keyOf,
  ) {
    final best = <String, int>{};
    for (final result in results) {
      if (result.isPending) continue;
      final key = keyOf(result);
      final current = best[key];
      if (current == null || result.score > current) best[key] = result.score;
    }
    return best;
  }

  static Map<String, int> attemptCounts(List<ExerciseResult> results) {
    final counts = <String, int>{};
    for (final result in results) {
      counts[result.exerciseId] = (counts[result.exerciseId] ?? 0) + 1;
    }
    return counts;
  }

  static Map<String, ExerciseResult> latestResults(
      List<ExerciseResult> results) {
    final latest = <String, ExerciseResult>{};
    for (final result in results) {
      final existing = latest[result.exerciseId];
      final submittedAt = result.submittedAt;
      if (existing == null) {
        latest[result.exerciseId] = result;
        continue;
      }
      final existingAt = existing.submittedAt;
      if (submittedAt != null &&
          (existingAt == null || submittedAt.isAfter(existingAt))) {
        latest[result.exerciseId] = result;
      }
    }
    return latest;
  }

  static String formatDueDate(DateTime? dueDate) {
    if (dueDate == null) return '';
    return DateFormat('d MMM yyyy').format(dueDate);
  }

  static String dueDateLabel(DateTime? dueDate, {required bool isOverdue}) {
    if (dueDate == null) return '';
    if (isOverdue) return 'Overdue · ${formatDueDate(dueDate)}';
    return 'Due ${formatDueDate(dueDate)}';
  }

  /// To do, overdue and done; [done] = [doneIds] of the student's results.
  static ({int pending, int overdue, int done}) homeworkCounts(
    List<StudentAssignedExercise> items, {
    required Set<String> done,
  }) {
    var pending = 0;
    var overdue = 0;
    var handedIn = 0;
    for (final item in items) {
      if (done.contains(item.exercise.id)) {
        handedIn++;
      } else if (item.assignment.isOverdue) {
        overdue++;
      } else {
        pending++;
      }
    }
    return (pending: pending, overdue: overdue, done: handedIn);
  }

  static Map<String, int> bestScoresByStudentExercise(
    List<ExerciseResult> results,
  ) =>
      _best(results, studentExerciseKey);

  /// The key of [bestScoresByStudentExercise] and [doneByStudentExercise].
  static String studentExerciseKey(ExerciseResult r) =>
      '${r.studentId}_${r.exerciseId}';

  static Set<String> doneByStudentExercise(Iterable<ExerciseResult> results) =>
      results.map(studentExerciseKey).toSet();

  /// Overdue first, then the nearest due date, then without a date, then
  /// done; by title inside each.
  static int compareAssigned(
    StudentAssignedExercise a,
    StudentAssignedExercise b, {
    required Set<String> done,
  }) {
    final aDone = done.contains(a.exercise.id);
    final bDone = done.contains(b.exercise.id);
    if (aDone != bDone) return aDone ? 1 : -1;

    if (!aDone) {
      // An overdue date is always before a coming one.
      final aDue = a.assignment.dueDate;
      final bDue = b.assignment.dueDate;
      if (aDue != null && bDue != null) {
        final byDate = aDue.compareTo(bDue);
        if (byDate != 0) return byDate;
      } else if (aDue != null || bDue != null) {
        return aDue != null ? -1 : 1;
      }
    }

    return a.exercise.title
        .toLowerCase()
        .compareTo(b.exercise.title.toLowerCase());
  }
}
