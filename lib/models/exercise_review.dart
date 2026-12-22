import '../services/exercise_play_service.dart';
import 'exercise_category.dart';

/// A word worth learning from a question that was not fully right, from the
/// Quiz word lists.
class ReviewWord {
  const ReviewWord({
    required this.hanzi,
    this.pinyin = '',
    this.indonesian = '',
    this.english = '',
  });

  final String hanzi;
  final String pinyin;
  final String indonesian;
  final String english;

  factory ReviewWord.fromServer(Map<String, dynamic> m) => ReviewWord(
        hanzi: m['h'] as String? ?? '',
        pinyin: m['p'] as String? ?? '',
        indonesian: m['id'] as String? ?? '',
        english: m['en'] as String? ?? '',
      );

  /// `{questionId: [word]}` as the review functions send it.
  static Map<String, List<ReviewWord>> mapFromServer(Object? raw) => {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.value case final List list)
              '${e.key}': [
                for (final w in list)
                  if (w is Map)
                    ReviewWord.fromServer(Map<String, dynamic>.from(w)),
              ],
      };
}

/// What one worksheet's recording says, shown at [questionId] (its first
/// listening question).
class ReviewTranscript {
  const ReviewTranscript({
    required this.questionId,
    this.audioUrl = '',
    this.text = '',
  });

  final String questionId;
  final String audioUrl;
  final String text;

  static List<ReviewTranscript> listFromServer(Object? raw) => [
        if (raw is List)
          for (final t in raw)
            if (t is Map)
              ReviewTranscript(
                questionId: t['questionId'] as String? ?? '',
                audioUrl: t['audioUrl'] as String? ?? '',
                text: t['text'] as String? ?? '',
              ),
      ];
}

/// The teacher's side of one answer.
class ReviewMarking {
  const ReviewMarking({
    required this.marked,
    this.points = 0,
    this.rubric,
    this.comment = '',
    this.correction = '',
    this.markedByName = '',
  });

  /// False while the answer still waits for a teacher.
  final bool marked;
  final double points;

  /// Free writing: `grammar`, `vocabulary`, `content`.
  final Map<String, int>? rubric;
  final String comment;

  /// The student's text as the teacher corrected it.
  final String correction;
  final String markedByName;

  static ReviewMarking? fromServer(Object? raw) {
    if (raw is! Map) return null;
    final rubric = raw['rubric'];
    return ReviewMarking(
      marked: raw['status'] == 'marked',
      points: (raw['points'] as num?)?.toDouble() ?? 0,
      rubric: rubric is Map
          ? {
              for (final e in rubric.entries)
                if (e.value is num) '${e.key}': (e.value as num).toInt(),
            }
          : null,
      comment: raw['comment'] as String? ?? '',
      correction: raw['correction'] as String? ?? '',
      markedByName: raw['markedByName'] as String? ?? '',
    );
  }
}

/// Everything the result page shows: one attempt with its questions, the
/// student's answers and the review. From `getExerciseReview`
/// ([ExercisePlayService.getReview]), or from a session just finished
/// ([ExerciseReviewData.fromSession]).
class ExerciseReviewData {
  const ExerciseReviewData({
    this.resultId = '',
    this.exerciseId = '',
    this.title = '',
    this.category = '',
    this.studentId = '',
    this.studentName = '',
    this.answersSaved = true,
    this.missingQuestions = 0,
    this.submittedAt,
    this.attemptNo,
    this.durationSeconds,
    required this.questions,
    required this.answers,
    required this.result,
  });

  /// Empty for a mistakes session (it saves no result).
  final String resultId;
  final String exerciseId;
  final String title;

  /// Type of exercise as stored (`exercise`, `exam`…), see [categoryType].
  final String category;

  /// Empty when built from a session: it is the signed-in student.
  final String studentId;
  final String studentName;

  /// False for attempts sent before answers were kept: only right or wrong
  /// is known, not what the student answered.
  final bool answersSaved;

  /// Questions no longer in the bank, left out of [questions].
  final int missingQuestions;
  final DateTime? submittedAt;
  final int? attemptNo;
  final int? durationSeconds;

  /// In play order.
  final List<PlayQuestion> questions;
  final Map<String, PlayAnswer> answers;
  final PlayResult result;

  ExerciseCategory get categoryType => ExerciseCategory.fromValue(category);

  /// Exam or HSK simulation: a server clock, no practice from it.
  bool get isExam =>
      categoryType == ExerciseCategory.exam ||
      categoryType == ExerciseCategory.hskSimulation;

  /// See [PlayResult.wrongIds].
  List<String> get wrongIds => result.wrongIds(questions);

  factory ExerciseReviewData.fromSession(
    ExercisePlaySession session,
    PlayResult result, {
    DateTime? submittedAt,
  }) =>
      ExerciseReviewData(
        resultId: result.resultId,
        exerciseId: session.exercise.id,
        title: session.exercise.title,
        category: session.category.value,
        submittedAt: submittedAt,
        attemptNo: result.attemptNo,
        durationSeconds: result.durationSeconds,
        questions: session.questions,
        answers: session.answers,
        result: result,
      );

  factory ExerciseReviewData.fromServer(Map<String, dynamic> m) {
    final questions =
        PlayQuestion.listFromServer(m['questions'] as List? ?? const []);
    final answers = <String, PlayAnswer>{};
    final raw = m['answers'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        final a = v is Map
            ? PlayAnswer.fromJson(Map<String, dynamic>.from(v))
            : null;
        if (a != null) answers['${e.key}'] = a;
      }
    }
    final ms = (m['submittedAtMs'] as num?)?.toInt();
    return ExerciseReviewData(
      resultId: m['resultId'] as String? ?? '',
      exerciseId: m['exerciseId'] as String? ?? '',
      title: m['title'] as String? ?? '',
      category: m['category'] as String? ?? '',
      studentId: m['studentId'] as String? ?? '',
      studentName: m['studentName'] as String? ?? '',
      answersSaved: m['answersSaved'] != false,
      missingQuestions: (m['missingQuestions'] as num?)?.toInt() ?? 0,
      submittedAt: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
      attemptNo: (m['attemptNo'] as num?)?.toInt(),
      durationSeconds: (m['durationSeconds'] as num?)?.toInt(),
      questions: questions,
      answers: answers,
      result: PlayResult.fromServer(m, questionCount: questions.length),
    );
  }
}
