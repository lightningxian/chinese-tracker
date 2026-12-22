import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../services/firestore_service.dart';
import '../../services/package_check.dart';

/// Everything the Assign window reads and writes.
abstract class ExerciseAssignSource {
  Stream<List<ExerciseAssignment>> watchAssignments(String exerciseId);
  Stream<List<AppUser>> watchStudents();

  /// What is still missing before students may open [exercise].
  Future<List<PackageProblem>> problemsOf(Exercise exercise);
  Future<void> publish(String exerciseId);
  Future<void> save({
    required String exerciseId,
    required Set<String> added,
    required Set<String> dateChanged,
    required Set<String> removed,
    required DateTime? dueDate,
  });
}

class FirebaseExerciseAssignSource implements ExerciseAssignSource {
  FirebaseExerciseAssignSource(this._firestore, {required this.teacherId});

  final FirestoreService _firestore;

  /// Written on new assignments: who gave the homework.
  final String teacherId;

  @override
  Stream<List<ExerciseAssignment>> watchAssignments(String exerciseId) =>
      _firestore.watchAssignmentsForExercise(exerciseId);

  @override
  Stream<List<AppUser>> watchStudents() => _firestore.watchAllStudents();

  @override
  Future<List<PackageProblem>> problemsOf(Exercise exercise) => packageProblems(
        bankSheets: exercise.bankSheets,
        bankQuestionIds: exercise.bankQuestionIds,
        source: FirestorePackageCheckSource(service: _firestore),
      );

  @override
  Future<void> publish(String exerciseId) =>
      _firestore.setExercisesPublished([exerciseId], true);

  @override
  Future<void> save({
    required String exerciseId,
    required Set<String> added,
    required Set<String> dateChanged,
    required Set<String> removed,
    required DateTime? dueDate,
  }) =>
      _firestore.saveExerciseAssignments(
        exerciseId: exerciseId,
        teacherId: teacherId,
        added: added,
        dateChanged: dateChanged,
        removed: removed,
        dueDate: dueDate,
      );
}

/// What a save did, for the message (owner 2026-12-22).
@immutable
class AssignOutcome {
  const AssignOutcome({
    required this.added,
    required this.datesChanged,
    required this.removed,
    required this.published,
    required this.stillDraft,
  });

  final int added;
  final int datesChanged;
  final int removed;

  /// The draft was published by this save.
  final bool published;

  /// Saved, but students cannot see it until it is published.
  final bool stillDraft;

  bool get nothingChanged =>
      added == 0 && datesChanged == 0 && removed == 0 && !published;
}

/// The Assign window: who is ticked, the due date, and what a save changes.
/// Changes other people make while it is open are taken over, so saving
/// never undoes them.
class ExerciseAssignViewModel extends ChangeNotifier {
  ExerciseAssignViewModel({required this.exercise, required this.source})
      : levelFilter = (exercise.level ?? '').isEmpty ? null : exercise.level {
    _subs = [
      source.watchAssignments(exercise.id).listen(_onAssignments, onError: _onError),
      source.watchStudents().listen(_onStudents, onError: _onError),
    ];
    unawaited(checkPackage());
  }

  final Exercise exercise;
  final ExerciseAssignSource source;
  late final List<StreamSubscription<Object?>> _subs;
  bool _disposed = false;

  /// The present assignment of each student; null until they arrive.
  Map<String, ExerciseAssignment>? _assigned;
  List<AppUser>? _students;
  Object? loadError;

  final Set<String> selected = {};
  String? levelFilter;
  String search = '';
  bool saving = false;

  /// Why the package may not go to students; empty = ready or not known yet.
  List<PackageProblem> problems = const [];

  // The date the teacher chose here; [_dateTouched] with null = cleared.
  DateTime? _chosenDate;
  bool _dateTouched = false;

  bool get loading => (_assigned == null || _students == null) && loadError == null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _onError(Object e) {
    loadError = e;
    _notify();
  }

  void _onStudents(List<AppUser> list) {
    _students = list;
    _notify();
  }

  void _onAssignments(List<ExerciseAssignment> list) {
    final before = _assigned?.keys.toSet() ?? const <String>{};
    final now = {for (final a in list) a.studentId: a};
    selected
      ..addAll(now.keys.where((id) => !before.contains(id)))
      ..removeWhere((id) => before.contains(id) && !now.containsKey(id));
    _assigned = now;
    _notify();
  }

  // ── the list ──

  ExerciseAssignment? assignmentOf(String studentId) => _assigned?[studentId];

  /// Active students of the chosen level that match the search, by name.
  List<AppUser> get visible {
    final needle = search.trim().toLowerCase();
    return [
      for (final s in _students ?? const <AppUser>[])
        if (s.isStudent &&
            s.active &&
            (levelFilter == null || s.level == levelFilter) &&
            s.matchesSearch(needle))
          s,
    ]..sort((a, b) => a.staffLabel.compareTo(b.staffLabel));
  }

  void setSearch(String v) {
    search = v;
    _notify();
  }

  void setLevel(String? v) {
    levelFilter = v;
    _notify();
  }

  void toggle(String id, bool on) {
    on ? selected.add(id) : selected.remove(id);
    _notify();
  }

  void selectAllShown() {
    selected.addAll(visible.map((s) => s.uid));
    _notify();
  }

  void clearSelection() {
    selected.clear();
    _notify();
  }

  // ── the due date ──

  static DateTime? _dayOf(DateTime? d) =>
      d == null ? null : DateTime(d.year, d.month, d.day);

  Set<DateTime?> get _presentDates =>
      {for (final a in _assigned?.values ?? const <ExerciseAssignment>[]) _dayOf(a.dueDate)};

  /// The assigned students do not share one date, and none was chosen here.
  bool get differentDates => !_dateTouched && _presentDates.length > 1;

  /// The date in the box: the chosen one, else the one the assigned students
  /// share. Null = no due date (or [differentDates]).
  DateTime? get dueDate => _dateTouched
      ? _chosenDate
      : _presentDates.length == 1
          ? _presentDates.first
          : null;

  /// The box shows the present date of the assigned students and that day has
  /// passed: students added now would be late at once, so they get no date.
  bool get presentDatePassed {
    final due = dueDate;
    return !_dateTouched && due != null && due.isBefore(_dayOf(DateTime.now())!);
  }

  /// Null clears the due date.
  void setDueDate(DateTime? d) {
    _chosenDate = _dayOf(d);
    _dateTouched = true;
    _notify();
  }

  // ── saving ──

  Set<String> get added =>
      selected.where((id) => !(_assigned ?? const {}).containsKey(id)).toSet();

  Set<String> get removed => (_assigned ?? const <String, ExerciseAssignment>{})
      .keys
      .where((id) => !selected.contains(id))
      .toSet();

  /// Assigned students who stay and get another date.
  Set<String> get dateChanged => !_dateTouched
      ? const {}
      : {
          for (final a in _assigned?.values ?? const <ExerciseAssignment>[])
            if (selected.contains(a.studentId) && _dayOf(a.dueDate) != _chosenDate)
              a.studentId,
        };

  /// Reads the package again (on opening, before a save, and after a
  /// worksheet was opened from here).
  Future<void> checkPackage() async {
    try {
      problems = await source.problemsOf(exercise);
    } catch (_) {
      // Only a warning here; [save] checks again and passes its error on.
      return;
    }
    _notify();
  }

  /// Saves, and publishes a draft with [publish]. Null = refused, see
  /// [problems]. Errors are passed on for the screen to show.
  Future<AssignOutcome?> save({bool publish = false}) async {
    if (saving || _assigned == null) return null;
    saving = true;
    _notify();
    try {
      final makePublic = publish && !exercise.isPublished;
      final visibleAfter = exercise.isPublished || makePublic;
      // A draft nobody sees may be kept; a published package only loses
      // students or changes dates while something is missing.
      if (makePublic || (visibleAfter && added.isNotEmpty)) {
        problems = await source.problemsOf(exercise);
        if (problems.isNotEmpty) return null;
      }
      final a = added, c = dateChanged, r = removed;
      if (a.isNotEmpty || c.isNotEmpty || r.isNotEmpty) {
        await source.save(
          exerciseId: exercise.id,
          added: a,
          dateChanged: c,
          removed: r,
          dueDate: presentDatePassed ? null : dueDate,
        );
      }
      if (makePublic) await source.publish(exercise.id);
      return AssignOutcome(
        added: a.length,
        datesChanged: c.length,
        removed: r.length,
        published: makePublic,
        stillDraft: !visibleAfter,
      );
    } finally {
      saving = false;
      _notify();
    }
  }
}
