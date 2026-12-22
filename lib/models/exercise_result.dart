import 'package:cloud_firestore/cloud_firestore.dart';

import 'exercise_category.dart';

/// The points of one question of an attempt (`points` on the result).
class QuestionPoints {
  const QuestionPoints({
    required this.earned,
    required this.max,
    this.skill = '',
    this.review = false,
    this.reason = '',
    this.marked = false,
  });

  final double earned;
  final double max;
  final String skill;

  /// The answer waits for a teacher.
  final bool review;

  /// How it was scored (`exact`, `wrong`, `tone`, `free_writing`…).
  final String reason;

  /// A teacher gave [earned].
  final bool marked;

  /// 0 to 1.
  double get credit => max <= 0 ? 0 : (earned / max).clamp(0, 1).toDouble();
  bool get isRight => max > 0 && earned >= max;

  static Map<String, QuestionPoints> mapFrom(Object? raw) => {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.value case final Map v)
              '${e.key}': QuestionPoints(
                earned: (v['earned'] as num?)?.toDouble() ?? 0,
                max: (v['max'] as num?)?.toDouble() ?? 0,
                skill: v['skill'] as String? ?? '',
                review: v['review'] == true,
                reason: v['reason'] as String? ?? '',
                marked: v['marked'] == true,
              ),
      };
}

/// One submitted attempt at an exercise. Attempts since 2026-11-11 also carry
/// the counts, the time taken, the exercise title and its type of exercise
/// (written by the `finishExercise` function, or by the app for the old
/// exercises that still keep their questions in the document); older results
/// have only the score.
class ExerciseResult {
  const ExerciseResult({
    required this.id,
    required this.studentId,
    required this.exerciseId,
    required this.score,
    this.submittedAt,
    this.correct,
    this.total,
    this.durationSeconds,
    this.exerciseTitle,
    this.category,
    this.late = false,
    this.attemptNo,
    this.status = 'final',
    this.points = const {},
  });

  final String id;
  final String studentId;
  final String exerciseId;

  /// 0 to 100.
  final int score;
  final DateTime? submittedAt;
  final int? correct;
  final int? total;

  /// Seconds between opening the questions and submitting.
  final int? durationSeconds;

  /// Title at the time of the attempt, so history survives a rename or
  /// a deleted exercise.
  final String? exerciseTitle;

  /// Type of exercise of the package's first worksheet.
  final ExerciseCategory? category;

  /// One-attempt exam submitted after its clock ran out: scored 0.
  final bool late;

  /// Build 9D: which attempt of a timed exam package (null for practice).
  final int? attemptNo;

  /// `final`, or `pending_marking` while answers wait for a teacher (the
  /// score is not final then). Old results have no status: final.
  final String status;
  bool get isPending => status == 'pending_marking';

  /// Points by question id; empty on results saved before 2026-11-17.
  final Map<String, QuestionPoints> points;

  bool get hasCounts => correct != null && total != null && total! > 0;

  factory ExerciseResult.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return ExerciseResult.fromMap(doc.id, doc.data() ?? {});
  }

  factory ExerciseResult.fromMap(String id, Map<String, dynamic> data) {
    final category = data['category'];
    return ExerciseResult(
      id: id,
      studentId: data['studentId'] as String? ?? '',
      exerciseId: data['exerciseId'] as String? ?? '',
      score: (data['score'] as num?)?.toInt() ?? 0,
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate(),
      correct: (data['correct'] as num?)?.toInt(),
      total: (data['total'] as num?)?.toInt(),
      durationSeconds: (data['durationSeconds'] as num?)?.toInt(),
      exerciseTitle: data['exerciseTitle'] as String?,
      category:
          category is String ? ExerciseCategory.fromValue(category) : null,
      late: data['late'] == true,
      attemptNo: (data['attemptNo'] as num?)?.toInt(),
      status: data['status'] as String? ?? 'final',
      points: QuestionPoints.mapFrom(data['points']),
    );
  }
}
