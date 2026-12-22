import 'package:cloud_functions/cloud_functions.dart';

import '../core/session/active_firebase.dart';
import '../models/exercise.dart';
import '../models/exercise_category.dart';
import '../models/exercise_review.dart';
import '../models/exercise_type.dart';

/// Thrown by [ExercisePlayService.start] for an exercise made before the
/// question bank (questions and keys inside the exercise doc). Those are no
/// longer playable: the keys would be readable and the score would be
/// written by the client (closed 2026-11-12).
class LegacyExerciseException implements Exception {
  const LegacyExerciseException();
}

/// One question as the student plays it: no answer key on board. Questions
/// come from the `startExercise` function; the key and the explanation come
/// back only with the review from [ExercisePlaySession.finish].
class PlayQuestion {
  const PlayQuestion({
    required this.id,
    required this.type,
    required this.prompt,
    this.options = const [],
    this.segments = const [],
    this.keyword = '',
    this.imageUrl = '',
    this.audioUrl = '',
    this.blankNumber,
    this.optionImageUrls = const [],
    this.skill = '',
    this.section = '',
    this.sectionAudioUrl = '',
    this.keywords = const [],
    this.sourceText = '',
    this.sourceSeconds = 0,
    this.context = '',
  });

  /// Standard Course (owner 2026-11-25): the textbook dialogues and new
  /// words this question is about; empty for other worksheets.
  final String context;

  /// Free writing (essay): words to use, and a text shown for
  /// [sourceSeconds] before it is hidden (HSK 6). None of these is a key.
  final List<String> keywords;
  final String sourceText;
  final int sourceSeconds;

  final String id;
  final ExerciseType type;
  final String prompt;

  /// Picture choices: one image per entry of [options] (HSK listening
  /// part 1). Empty for text choices.
  final List<String> optionImageUrls;

  /// Skill the question counts for (`listening`, `reading`, `typing`), as
  /// stored in the bank; used for the marks per part of an HSK paper.
  final String skill;

  /// Heading of the part of the paper (`一、听力 · 第一部分 · 第1-5题`),
  /// empty for plain worksheets.
  final String section;

  /// One recording for the whole listening part; the same URL on every
  /// question of that part.
  final String sectionAudioUrl;

  /// Choices (multiple choice, listening) or the shared word bank
  /// (matching, fill in the blank).
  final List<String> options;

  /// Compose sentences: the parts, already shuffled.
  final List<String> segments;

  /// Pinyin hint (type the hanzi) or the word to use (picture sentence).
  final String keyword;
  final String imageUrl;
  final String audioUrl;
  final int? blankNumber;

  /// The same question with another prompt (a story's question shown under
  /// its story, owner 2026-12-21).
  PlayQuestion withPrompt(String text) => PlayQuestion(
        id: id,
        type: type,
        prompt: text,
        options: options,
        segments: segments,
        keyword: keyword,
        imageUrl: imageUrl,
        audioUrl: audioUrl,
        blankNumber: blankNumber,
        optionImageUrls: optionImageUrls,
        skill: skill,
        section: section,
        sectionAudioUrl: sectionAudioUrl,
        keywords: keywords,
        sourceText: sourceText,
        sourceSeconds: sourceSeconds,
        context: context,
      );

  bool get isTyped => type.isTyped;
  bool get usesWordBank =>
      type == ExerciseType.matching || type == ExerciseType.readingCloze;
  bool get isCompose => type == ExerciseType.composeSentences;
  bool get hasPictureOptions => optionImageUrls.isNotEmpty;

  factory PlayQuestion.fromServer(Map<String, dynamic> m) => PlayQuestion(
        id: m['id'] as String? ?? '',
        type: ExerciseType.fromValue(m['type'] as String?),
        prompt: m['prompt'] as String? ?? '',
        options: List<String>.from(m['options'] as List? ?? const []),
        segments: List<String>.from(m['segments'] as List? ?? const []),
        keyword: m['keyword'] as String? ?? '',
        imageUrl: m['imageUrl'] as String? ?? '',
        audioUrl: m['audioUrl'] as String? ?? '',
        blankNumber: (m['blankNumber'] as num?)?.toInt(),
        optionImageUrls:
            List<String>.from(m['optionImageUrls'] as List? ?? const []),
        skill: m['skill'] as String? ?? '',
        keywords: List<String>.from(m['keywords'] as List? ?? const []),
        sourceText: m['sourceText'] as String? ?? '',
        sourceSeconds: (m['sourceSeconds'] as num?)?.toInt() ?? 0,
        section: m['section'] as String? ?? '',
        sectionAudioUrl: m['sectionAudioUrl'] as String? ?? '',
        context: m['context'] as String? ?? '',
      );

  /// The server sends a worksheet's context once (`contextSame` on the
  /// questions after it): the text is carried forward here.
  static List<PlayQuestion> listFromServer(List raw) {
    var last = '';
    return [
      for (final q in raw)
        () {
          final m = Map<String, dynamic>.from(q as Map);
          if (m['contextSame'] == true) {
            m['context'] = last;
          } else {
            last = m['context'] as String? ?? '';
          }
          return PlayQuestion.fromServer(m);
        }(),
    ];
  }
}

/// What the student answered: exactly one of the three fields is set.
class PlayAnswer {
  const PlayAnswer.index(int this.index)
      : order = null,
        text = null;
  const PlayAnswer.order(List<String> this.order)
      : index = null,
        text = null;
  const PlayAnswer.text(String this.text)
      : index = null,
        order = null;

  final int? index;
  final List<String>? order;
  final String? text;

  Map<String, dynamic> toJson() => {
        if (index != null) 'index': index,
        if (order != null) 'order': order,
        if (text != null) 'text': text,
      };

  /// The opposite of [toJson]; null when none of the fields is there.
  static PlayAnswer? fromJson(Map<String, dynamic> m) {
    final index = (m['index'] as num?)?.toInt();
    if (index != null) return PlayAnswer.index(index);
    final order = m['order'];
    if (order is List) return PlayAnswer.order([for (final e in order) '$e']);
    final text = m['text'];
    if (text is String) return PlayAnswer.text(text);
    return null;
  }
}

/// Outcome of one question in the review, with the key for the result page.
class AnswerCheck {
  const AnswerCheck({
    required this.correct,
    this.answered = true,
    this.correctIndex,
    this.correctOrder = const [],
    this.accepted = const [],
    this.keyword = '',
    this.explanation = '',
    this.credit,
    this.needsMarking = false,
    this.keywords = const [],
    this.markedPoints,
    this.maxPoints,
    this.noKey = false,
    this.alsoOrders = const [],
    this.marking,
  });

  final bool correct;

  /// The bank has no answer for this question yet: it is left out of the
  /// score, neither right nor wrong (owner 2026-12-22).
  final bool noKey;

  /// Word order: other fully right sentences, beside [correctOrder].
  final List<String> alsoOrders;

  /// The teacher's part of an exercise review: the marks per rubric part,
  /// the comment and the corrected text. Null when no teacher is involved;
  /// `marked` is false while the answer still waits.
  final ReviewMarking? marking;

  /// Build 2A: 1, 0.5 (a typed answer that is nearly right) or 0; null from
  /// older servers.
  final double? credit;

  /// A teacher still has to look at this answer (half credit, free writing).
  final bool needsMarking;

  /// Free writing: the words the answer had to use.
  final List<String> keywords;

  /// Points the teacher gave (test review), when marked.
  final double? markedPoints;
  final double? maxPoints;

  bool get isHalf => credit != null && credit! > 0 && credit! < 1;

  /// False when the student skipped the question (counted as wrong).
  final bool answered;
  final int? correctIndex;
  final List<String> correctOrder;
  final List<String> accepted;
  final String keyword;

  /// The teacher's note on why the key is right; empty when none.
  final String explanation;

  factory AnswerCheck.fromServer(Map<String, dynamic> m) {
    final key =
        Map<String, dynamic>.from(m['correctAnswer'] as Map? ?? const {});
    return AnswerCheck(
      correct: m['correct'] == true,
      answered: m['answered'] != false,
      correctIndex: (key['index'] as num?)?.toInt(),
      correctOrder: List<String>.from(key['order'] as List? ?? const []),
      accepted: List<String>.from(key['accepted'] as List? ?? const []),
      keyword: key['keyword'] as String? ?? '',
      explanation: m['explanation'] as String? ?? '',
      credit: (m['credit'] as num?)?.toDouble(),
      needsMarking: m['needsMarking'] == true &&
          (m['marking'] as Map?)?['status'] != 'marked',
      keywords: List<String>.from(key['keywords'] as List? ?? const []),
      markedPoints: (m['marking'] as Map?)?['status'] == 'marked'
          ? ((m['marking'] as Map)['points'] as num?)?.toDouble()
          : null,
      maxPoints: (m['maxPoints'] as num?)?.toDouble(),
      noKey: m['noKey'] == true,
      alsoOrders: [for (final s in (key['also'] as List? ?? const [])) '$s'],
      marking: ReviewMarking.fromServer(m['marking']),
    );
  }
}

/// What the player knows before fetching the questions (`startExercise`
/// with `peek`): exams and HSK simulations allow one attempt and show a
/// start screen first.
class ExercisePeek {
  const ExercisePeek({
    required this.category,
    required this.oneAttempt,
    required this.questionCount,
    this.timeLimitMinutes,
    this.started = false,
    this.finished = false,
    this.remainingSeconds,
    this.attemptNo = 0,
    this.attempts = const [],
  });

  final ExerciseCategory category;
  final bool oneAttempt;
  final int questionCount;
  final int? timeLimitMinutes;

  /// One-attempt only: the clock already runs (reload) / the attempt is over.
  final bool started;
  final bool finished;
  final int? remainingSeconds;

  /// Build 9D: the number of the latest attempt (0 = never started) and the
  /// earlier attempts' results, oldest first.
  final int attemptNo;
  final List<AttemptSummary> attempts;

  /// The number the next new attempt gets.
  int get nextAttemptNo => attemptNo + 1;

  factory ExercisePeek.fromServer(Map<String, dynamic> m) => ExercisePeek(
        category: ExerciseCategory.fromValue(m['category'] as String?),
        oneAttempt: m['oneAttempt'] == true,
        questionCount: (m['questionCount'] as num?)?.toInt() ?? 0,
        timeLimitMinutes: (m['timeLimitMinutes'] as num?)?.toInt(),
        started: m['started'] == true,
        finished: m['finished'] == true,
        remainingSeconds: (m['remainingSeconds'] as num?)?.toInt(),
        attemptNo: (m['attemptNo'] as num?)?.toInt() ?? 0,
        attempts: [
          for (final a in (m['attempts'] as List? ?? const []))
            if (a is Map) AttemptSummary.fromServer(Map<String, dynamic>.from(a)),
        ],
      );
}

/// Build 9D: one earlier attempt of a timed exam package.
class AttemptSummary {
  const AttemptSummary({
    required this.attemptNo,
    required this.score,
    required this.earned,
    required this.possible,
    this.submittedAt,
    this.late = false,
    this.pendingMarking = false,
    this.bySkill = const {},
  });

  final int attemptNo;
  final int score;
  final int earned;
  final int possible;
  final DateTime? submittedAt;
  final bool late;
  final bool pendingMarking;
  final Map<String, SkillScore> bySkill;

  factory AttemptSummary.fromServer(Map<String, dynamic> m) {
    final ms = (m['submittedAtMs'] as num?)?.toInt();
    return AttemptSummary(
      attemptNo: (m['attemptNo'] as num?)?.toInt() ?? 0,
      score: (m['score'] as num?)?.toInt() ?? 0,
      earned: (m['earned'] as num?)?.toInt() ?? 0,
      possible: (m['possible'] as num?)?.toInt() ?? 0,
      submittedAt: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
      late: m['late'] == true,
      pendingMarking: m['status'] == 'pending_marking',
      bySkill: SkillScore.mapFromServer(m['bySkill']),
    );
  }
}

/// Right answers out of the questions of one skill (HSK part).
class SkillScore {
  const SkillScore({required this.correct, required this.total, this.credit});
  final int correct;
  final int total;

  /// Sum of the credits (0 to 1 each: half answers and a teacher's marks
  /// count for their share); null from results saved before 2026-12-22.
  final double? credit;

  /// 0–100, the way HSK reports each part.
  int get scaled =>
      total == 0 ? 0 : (((credit ?? correct) / total) * 100).round();

  static Map<String, SkillScore> mapFromServer(Object? raw) => {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.value case final Map v)
              '${e.key}': SkillScore(
                correct: (v['correct'] as num?)?.toInt() ?? 0,
                total: (v['total'] as num?)?.toInt() ?? 0,
                credit: (v['credit'] as num?)?.toDouble(),
              ),
      };
}

class PlayResult {
  const PlayResult({
    required this.score,
    required this.correct,
    required this.total,
    this.durationSeconds,
    this.review = const {},
    this.late = false,
    this.bySkill = const {},
    this.pendingMarking = false,
    this.attemptNo,
    this.resultId = '',
    this.earned,
    this.possible,
    this.open = 0,
    this.transcripts = const [],
    this.words = const {},
    this.left,
  });

  /// Id of the saved `exercise_results` document; empty for a mistakes
  /// session (it saves no result).
  final String resultId;

  /// Points given and points possible; null from older servers.
  final double? earned;
  final double? possible;

  /// Answers that still wait for a teacher's marks.
  final int open;

  /// What the recordings say, one per worksheet with a listening script.
  final List<ReviewTranscript> transcripts;

  /// Words to learn by question id, for questions not fully right.
  final Map<String, List<ReviewWord>> words;

  /// Mistakes session only: questions still on the student's list.
  final int? left;

  /// Same as [pendingMarking] (the name `ExerciseResult` uses).
  bool get isPending => pendingMarking;

  /// Questions the machine checked and found not fully right: what
  /// "Practise the N wrong ones" counts. Never free writing or a question
  /// without a key.
  List<String> wrongIds(Iterable<PlayQuestion> questions) => [
        for (final q in questions)
          if (!q.type.isTeacherMarked &&
              review[q.id] is AnswerCheck &&
              !review[q.id]!.correct &&
              !review[q.id]!.noKey)
            q.id,
      ];

  /// Reads what `finishExercise`, `finishMistakes` and `getExerciseReview`
  /// return. [questionCount] stands in for a missing total.
  factory PlayResult.fromServer(
    Map<String, dynamic> m, {
    int questionCount = 0,
    int? durationSeconds,
  }) {
    final review = <String, AnswerCheck>{};
    for (final item in m['review'] as List? ?? const []) {
      final entry = Map<String, dynamic>.from(item as Map);
      final id = entry['questionId'] as String? ?? '';
      if (id.isNotEmpty) review[id] = AnswerCheck.fromServer(entry);
    }
    return PlayResult(
      score: (m['score'] as num?)?.toInt() ?? 0,
      correct: (m['correct'] as num?)?.toInt() ?? 0,
      total: (m['total'] as num?)?.toInt() ?? questionCount,
      durationSeconds:
          durationSeconds ?? (m['durationSeconds'] as num?)?.toInt(),
      review: review,
      late: m['late'] == true,
      bySkill: SkillScore.mapFromServer(m['bySkill']),
      pendingMarking: m['status'] == 'pending_marking',
      attemptNo: (m['attemptNo'] as num?)?.toInt(),
      resultId: m['resultId'] as String? ?? '',
      earned: (m['earned'] as num?)?.toDouble(),
      possible: (m['possible'] as num?)?.toDouble(),
      open: (m['open'] as num?)?.toInt() ?? 0,
      transcripts: ReviewTranscript.listFromServer(m['transcripts']),
      words: ReviewWord.mapFromServer(m['words']),
      left: (m['left'] as num?)?.toInt(),
    );
  }

  /// Build 9D: which attempt of a timed exam this was (null for practice).
  final int? attemptNo;

  /// Build 2A: some answers wait for a teacher; the score is not final.
  final bool pendingMarking;

  /// Marks per skill (`listening`, `reading`, `typing`…), when the server
  /// sent them.
  final Map<String, SkillScore> bySkill;

  final int score;
  final int correct;
  final int total;
  final int? durationSeconds;

  /// One-attempt exam submitted after the server clock ran out: not scored.
  final bool late;

  /// Review by question id, in no particular order: the screen walks its
  /// own question list.
  final Map<String, AnswerCheck> review;
}

/// A running attempt. Built by [ExercisePlayService.start]; the screen only
/// sees questions, stores answers, and gets the review with the final score.
abstract class ExercisePlaySession {
  Exercise get exercise;
  List<PlayQuestion> get questions;
  String get passage;

  /// Type of exercise of the package (its first worksheet's).
  ExerciseCategory get category;

  /// Seconds left on the server clock of a one-attempt exam, else null (the
  /// player then uses the package's own time limit from the start).
  int? get remainingSeconds;

  /// Which attempt of a one-attempt exam this is; null for practice.
  int? get attemptNo;

  /// Answers given so far, by question id (read-only view).
  Map<String, PlayAnswer> get answers;

  /// Records the student's answer to [question]; null clears it.
  void answer(PlayQuestion question, PlayAnswer? answer);

  /// Scores the whole attempt and records the result; [durationSeconds] is
  /// the time the student took. [submitId] (8 to 64 of `A-Za-z0-9_-`, made
  /// once per attempt) makes sending again safe: the server saves an attempt
  /// once and answers the same every time.
  Future<PlayResult> finish({required int durationSeconds, String? submitId});
}

/// Thrown by [ExercisePlayService.startMistakes] when nothing is left to
/// practise.
class NoMistakesException implements Exception {
  const NoMistakesException();
}

/// What `remindHomework` did: bells sent, students skipped (they finished,
/// or were reminded today).
class HomeworkReminder {
  const HomeworkReminder({required this.sent, required this.skipped});
  final int sent;
  final int skipped;
}

class ExercisePlayService {
  ExercisePlayService({FirebaseFunctions? functions})
      : _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFunctions _functions;

  /// What the exercise is, without fetching the questions or starting the
  /// clock of a one-attempt exam.
  Future<ExercisePeek> peek(Exercise exercise) async {
    if (!exercise.isPackage) throw const LegacyExerciseException();
    final result = await _functions
        .httpsCallable('startExercise')
        .call({'exerciseId': exercise.id, 'peek': true});
    return ExercisePeek.fromServer(
        Map<String, dynamic>.from(result.data as Map));
  }

  /// Asks `startExercise` for the questions (and starts the server clock of
  /// a one-attempt exam). Throws [FirebaseFunctionsException]
  /// (`permission-denied` when the exercise is not assigned to the student,
  /// `failed-precondition` with details `reason: already-attempted`) or
  /// [LegacyExerciseException].
  Future<ExercisePlaySession> start(Exercise exercise,
      {bool newAttempt = false}) async {
    if (!exercise.isPackage) throw const LegacyExerciseException();
    final result = await _functions
        .httpsCallable('startExercise')
        .call({'exerciseId': exercise.id, if (newAttempt) 'newAttempt': true});
    final data = Map<String, dynamic>.from(result.data as Map);
    final questions =
        PlayQuestion.listFromServer(data['questions'] as List? ?? const []);
    return _ServerSession(
      exercise: exercise,
      questions: questions,
      remainingSeconds: (data['remainingSeconds'] as num?)?.toInt(),
      attemptNo: (data['attemptNo'] as num?)?.toInt(),
      category: ExerciseCategory.fromValue(data['category'] as String?),
      functions: _functions,
    );
  }

  /// One saved attempt with its questions, answers and review: for the
  /// student, their linked parent and staff.
  Future<ExerciseReviewData> getReview(String resultId) async {
    final result = await _functions
        .httpsCallable('getExerciseReview')
        .call({'resultId': resultId});
    return ExerciseReviewData.fromServer(
        Map<String, dynamic>.from(result.data as Map));
  }

  /// A practice session of questions the student got wrong: those of one own
  /// result ([resultId]), or the ones due on their mistakes list. Throws
  /// [NoMistakesException] when there are none.
  Future<MistakesSession> startMistakes({String? resultId}) async {
    try {
      final result = await _functions
          .httpsCallable('startMistakes')
          .call({if (resultId != null) 'resultId': resultId});
      final data = Map<String, dynamic>.from(result.data as Map);
      return MistakesSession(
        sessionId: data['sessionId'] as String? ?? '',
        title: data['title'] as String? ?? '',
        questions:
            PlayQuestion.listFromServer(data['questions'] as List? ?? const []),
        service: this,
      );
    } on FirebaseFunctionsException catch (e) {
      final details = e.details;
      if (details is Map && details['reason'] == 'no-mistakes') {
        throw const NoMistakesException();
      }
      rethrow;
    }
  }

  /// Checks a mistakes session and updates the student's list. Safe to
  /// repeat. [MistakesSession.finish] calls it.
  Future<PlayResult> finishMistakes(
      String sessionId, Map<String, PlayAnswer> answers,
      {int? durationSeconds}) async {
    final result = await _functions.httpsCallable('finishMistakes').call({
      'sessionId': sessionId,
      'answers': _answersJson(answers),
    });
    return PlayResult.fromServer(
      Map<String, dynamic>.from(result.data as Map),
      questionCount: answers.length,
      durationSeconds: durationSeconds,
    );
  }

  /// Staff: a bell to each of [studentIds] (at most 100) who has not done
  /// [exerciseId] yet, once a day per student.
  Future<HomeworkReminder> remindHomework(
      String exerciseId, List<String> studentIds) async {
    final result = await _functions
        .httpsCallable('remindHomework')
        .call({'exerciseId': exerciseId, 'studentIds': studentIds});
    final m = Map<String, dynamic>.from(result.data as Map);
    return HomeworkReminder(
      sent: (m['sent'] as num?)?.toInt() ?? 0,
      skipped: (m['skipped'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> _answersJson(Map<String, PlayAnswer> answers) =>
      {for (final e in answers.entries) e.key: e.value.toJson()};
}

/// Keeps the student's answers until the attempt is submitted.
abstract class _AnswerStore implements ExercisePlaySession {
  final Map<String, PlayAnswer> _answers = {};

  @override
  Map<String, PlayAnswer> get answers => Map.unmodifiable(_answers);

  @override
  void answer(PlayQuestion question, PlayAnswer? answer) {
    if (answer == null) {
      _answers.remove(question.id);
    } else {
      _answers[question.id] = answer;
    }
  }
}

/// Package: questions come from Cloud Functions, and `finishExercise` checks
/// every answer at once, writes the result and returns the review.
class _ServerSession extends _AnswerStore {
  _ServerSession({
    required this.exercise,
    required this.questions,
    required this.remainingSeconds,
    required this.attemptNo,
    required this.category,
    required FirebaseFunctions functions,
  }) : _functions = functions;

  @override
  final Exercise exercise;
  @override
  final List<PlayQuestion> questions;
  @override
  final int? remainingSeconds;
  @override
  final int? attemptNo;
  @override
  final ExerciseCategory category;
  @override
  String get passage => exercise.passage;

  final FirebaseFunctions _functions;

  @override
  Future<PlayResult> finish(
      {required int durationSeconds, String? submitId}) async {
    final result = await _functions.httpsCallable('finishExercise').call({
      'exerciseId': exercise.id,
      'answers': ExercisePlayService._answersJson(_answers),
      'durationSeconds': durationSeconds,
      if (submitId != null) 'submitId': submitId,
    });
    return PlayResult.fromServer(
      Map<String, dynamic>.from(result.data as Map),
      questionCount: questions.length,
      durationSeconds: durationSeconds,
    );
  }
}

/// Mistakes practice: played like a package, but it saves no result; the
/// server only updates the student's list ([PlayResult.left] = still there).
class MistakesSession extends _AnswerStore {
  MistakesSession({
    required this.sessionId,
    required this.questions,
    required ExercisePlayService service,
    String title = '',
  })  : _service = service,
        exercise = Exercise(
          id: '',
          title: title,
          instructions: '',
          teacherId: '',
          questions: const [],
          order: 0,
        );

  final String sessionId;
  final ExercisePlayService _service;

  /// Stands in for the package: no id, no instructions, no time limit. The
  /// title may be empty (the screen then says "My mistakes").
  @override
  final Exercise exercise;
  @override
  final List<PlayQuestion> questions;
  @override
  int? get remainingSeconds => null;
  @override
  int? get attemptNo => null;
  @override
  ExerciseCategory get category => ExerciseCategory.exercise;
  @override
  String get passage => '';

  /// [submitId] is not needed: the session id already makes it safe to
  /// send again.
  @override
  Future<PlayResult> finish(
          {required int durationSeconds, String? submitId}) =>
      _service.finishMistakes(sessionId, _answers,
          durationSeconds: durationSeconds);
}
