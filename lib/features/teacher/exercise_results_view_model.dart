import 'package:flutter/foundation.dart';

import '../../core/refresh/app_refresh.dart';
import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../models/exercise_result.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';
import '../../services/exercise_play_service.dart';
import '../../services/firestore_service.dart';
import '../../services/list_pages_service.dart';
import '../../services/package_check.dart';

/// Everything the results page of one exercise reads and does.
abstract class ExerciseResultsSource {
  Future<Exercise?> exercise(String id);
  Future<List<ExerciseAssignment>> assignments(String exerciseId);
  Future<List<ExerciseResult>> results(String exerciseId);
  Future<Map<String, AppUser>> users(Set<String> ids);

  /// The questions in the order students get them, with their numbers.
  Future<List<PackageQuestion>> questions(Exercise exercise);
  Future<HomeworkReminder> remind(String exerciseId, List<String> studentIds);
}

class FirebaseExerciseResultsSource implements ExerciseResultsSource {
  FirebaseExerciseResultsSource(this._firestore, {ExercisePlayService? play})
      : _lists = ListPagesService(_firestore),
        _play = play ?? ExercisePlayService();

  final FirestoreService _firestore;
  final ListPagesService _lists;
  final ExercisePlayService _play;

  @override
  Future<Exercise?> exercise(String id) => _firestore.getExercise(id);

  @override
  Future<List<ExerciseAssignment>> assignments(String exerciseId) async =>
      (await _lists.assignmentsFor([exerciseId]))[exerciseId] ?? const [];

  @override
  Future<List<ExerciseResult>> results(String exerciseId) =>
      _lists.resultsOfExercise(exerciseId);

  @override
  Future<Map<String, AppUser>> users(Set<String> ids) => _lists.usersById(ids);

  @override
  Future<List<PackageQuestion>> questions(Exercise exercise) async {
    final sheets = await Future.wait([
      for (final code in exercise.bankSheets.toSet())
        _lists.sheetQuestions(code),
    ]);
    final singles = {
      for (final q in await FirestorePackageCheckSource(service: _firestore)
          .bankItems(exercise.bankQuestionIds.toSet().toList()))
        q.id: q,
    };
    // As the functions order a package: a question also named on its own
    // counts once, in its worksheet.
    final seen = <String>{};
    return [
      for (final items in sheets)
        for (final sheet in QuestionBankSheet.group(items))
          for (final (i, item) in sheet.items.indexed)
            if (seen.add(item.id))
              PackageQuestion(item: item, number: sheet.numberAt(i)),
      for (final id in exercise.bankQuestionIds)
        if (singles[id] case final item? when seen.add(id))
          PackageQuestion(item: item),
    ];
  }

  @override
  Future<HomeworkReminder> remind(String exerciseId, List<String> studentIds) =>
      _play.remindHomework(exerciseId, studentIds);
}

/// One question of the package; [number] as its worksheet prints it (null
/// for a question added on its own).
@immutable
class PackageQuestion {
  const PackageQuestion({required this.item, this.number});
  final QuestionBankItem item;
  final int? number;
}

enum StudentResultStatus {
  /// Assigned, no result, the due date has passed.
  late,

  /// Assigned, no result yet.
  notFinished,

  /// Sent; an answer waits for a teacher.
  waiting,
  done,
}

/// One student on the page.
@immutable
class StudentResultRow {
  const StudentResultRow({
    required this.studentId,
    required this.name,
    required this.status,
    required this.attempts,
    this.level,
    this.dueDate,
    this.assigned = true,
  });

  final String studentId;

  /// Empty when the account is gone.
  final String name;
  final String? level;
  final DateTime? dueDate;
  final StudentResultStatus status;

  /// False = did it, but it was taken away again.
  final bool assigned;

  /// Oldest first.
  final List<ExerciseResult> attempts;

  ExerciseResult? get first => attempts.firstOrNull;

  /// Best of the attempts whose score is final; null while there is none.
  int? get best {
    int? out;
    for (final r in attempts) {
      if (r.isPending) continue;
      if (out == null || r.score > out) out = r.score;
    }
    return out;
  }
}

/// How a question went on every student's first try.
@immutable
class QuestionResultRow {
  const QuestionResultRow({
    required this.question,
    required this.students,
    required this.right,
    required this.creditSum,
    required this.waiting,
  });

  final PackageQuestion question;

  /// First tries that count (a free writing answer counts once marked).
  final int students;

  /// How many of them were fully right.
  final int right;
  final double creditSum;

  /// Answers a teacher still has to mark.
  final int waiting;

  /// A teacher gives the points, so the percentage is the average mark.
  bool get byMarks =>
      question.item.type == ExerciseType.essay ||
      question.item.type == ExerciseType.pictureSentence;

  /// Percent right (free writing: average mark); null while nothing counts.
  int? get percent => students == 0
      ? null
      : ((byMarks ? creditSum : right) / students * 100).round();
}

/// Who did one exercise and how it went (owner 2026-12-22).
class ExerciseResultsViewModel extends ChangeNotifier {
  ExerciseResultsViewModel(this._source, this.exerciseId) {
    AppRefresh.tick.addListener(load);
    load();
  }

  final ExerciseResultsSource _source;
  final String exerciseId;
  bool _disposed = false;
  int _generation = 0;

  /// The first read; a refresh keeps the lists on screen.
  bool loading = true;
  Object? error;

  /// Null after [load] = the exercise was deleted.
  Exercise? exercise;
  List<StudentResultRow> students = const [];
  List<QuestionResultRow> questions = const [];

  /// The group on the Students tab; null = all.
  StudentResultStatus? group;

  bool reminding = false;

  /// Sent from this page; the button rests until the page is read again.
  bool reminded = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    AppRefresh.tick.removeListener(load);
    super.dispose();
  }

  Future<void> load() async {
    final gen = ++_generation;
    error = null;
    if (exercise == null) loading = true;
    _notify();
    try {
      final exF = _source.exercise(exerciseId);
      final assignmentsF = _source.assignments(exerciseId);
      final resultsF = _source.results(exerciseId);
      await Future.wait([exF, assignmentsF, resultsF]);
      final ex = await exF;
      final assignments = await assignmentsF;
      final results = await resultsF;
      final usersF = _source.users({
        for (final a in assignments) a.studentId,
        for (final r in results) r.studentId,
      });
      final itemsF = ex == null
          ? Future.value(const <PackageQuestion>[])
          : _source.questions(ex);
      await Future.wait([usersF, itemsF]);
      final users = await usersF;
      final items = await itemsF;
      if (_disposed || gen != _generation) return;
      exercise = ex;
      students = studentRows(assignments, results, users);
      questions = questionRows(items, students);
      reminded = false;
    } catch (e) {
      if (_disposed || gen != _generation) return;
      error = e;
    }
    loading = false;
    _notify();
  }

  // ── students ──

  static List<StudentResultRow> studentRows(
    List<ExerciseAssignment> assignments,
    List<ExerciseResult> results,
    Map<String, AppUser> users,
  ) {
    final attempts = <String, List<ExerciseResult>>{};
    for (final r in results) {
      attempts.putIfAbsent(r.studentId, () => []).add(r);
    }
    for (final list in attempts.values) {
      list.sort((a, b) => (a.submittedAt ?? DateTime(1970))
          .compareTo(b.submittedAt ?? DateTime(1970)));
    }
    StudentResultRow row(String id, ExerciseAssignment? a) {
      final mine = attempts[id] ?? const <ExerciseResult>[];
      return StudentResultRow(
        studentId: id,
        name: users[id]?.staffLabel ?? '',
        level: users[id]?.level,
        dueDate: a?.dueDate,
        assigned: a != null,
        attempts: mine,
        status: mine.isEmpty
            ? (a!.isOverdue
                ? StudentResultStatus.late
                : StudentResultStatus.notFinished)
            : mine.any((r) => r.isPending)
                ? StudentResultStatus.waiting
                : StudentResultStatus.done,
      );
    }

    final assigned = {for (final a in assignments) a.studentId};
    return [
      for (final a in assignments) row(a.studentId, a),
      for (final id in attempts.keys)
        if (!assigned.contains(id)) row(id, null),
    ]..sort((a, b) {
        final byStatus = a.status.index.compareTo(b.status.index);
        return byStatus != 0
            ? byStatus
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  List<StudentResultRow> get shownStudents => group == null
      ? students
      : [
          for (final s in students)
            if (s.status == group) s,
        ];

  int countOf(StudentResultStatus status) =>
      students.where((s) => s.status == status).length;

  void setGroup(StudentResultStatus? status) {
    group = status;
    _notify();
  }

  // ── reminders ──

  /// Assigned students without a result; none for a draft, which they
  /// cannot open.
  List<String> get toRemind => exercise?.isPublished != true
      ? const []
      : [
          for (final s in students)
            if (s.attempts.isEmpty) s.studentId,
        ];

  /// Errors are passed on for the screen to show.
  Future<HomeworkReminder> remind() async {
    reminding = true;
    _notify();
    try {
      final ids = toRemind;
      var sent = 0, skipped = 0;
      // The function takes 100 students a call.
      for (var i = 0; i < ids.length; i += 100) {
        final r =
            await _source.remind(exerciseId, ids.skip(i).take(100).toList());
        sent += r.sent;
        skipped += r.skipped;
      }
      reminded = true;
      return HomeworkReminder(sent: sent, skipped: skipped);
    } finally {
      reminding = false;
      _notify();
    }
  }

  // ── questions ──

  /// Hardest first; a question nobody answered yet is left out. Only first
  /// tries count, so repeats do not hide what was hard. A first try sent
  /// after an exam's time ran out has 0 points for everything: left out.
  static List<QuestionResultRow> questionRows(
    List<PackageQuestion> questions,
    List<StudentResultRow> students,
  ) {
    final firsts = [
      for (final s in students)
        if (s.first case final r? when !r.late && r.points.isNotEmpty) r.points,
    ];
    final rows = <QuestionResultRow>[];
    for (final q in questions) {
      var n = 0, right = 0, waiting = 0;
      var credit = 0.0;
      for (final points in firsts) {
        final p = points[q.item.id];
        if (p == null) continue;
        if (p.review) {
          waiting++;
          continue;
        }
        n++;
        credit += p.credit;
        if (p.isRight) right++;
      }
      if (n == 0 && waiting == 0) continue;
      rows.add(QuestionResultRow(
        question: q,
        students: n,
        right: right,
        creditSum: credit,
        waiting: waiting,
      ));
    }
    // A stable order: equal questions stay in package order.
    final order = {for (final (i, r) in rows.indexed) r: i};
    return rows
      ..sort((a, b) {
        final cmp = (a.percent ?? 101).compareTo(b.percent ?? 101);
        return cmp != 0 ? cmp : order[a]!.compareTo(order[b]!);
      });
  }
}
