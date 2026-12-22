part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. Lessons, exercises, assignments, results, grades and the question bank.
/// Same library as the service, so call sites are unchanged.
extension FirestoreServiceLearningData on FirestoreService {

  /// HSK level for several students at once (Users tab bulk action).
  Future<void> setUsersLevel(Iterable<String> userIds, String level) =>
      _updateUsers(
        userIds,
        {'level': LevelUtils.normalizeHskLevel(level) ?? level},
      );

  Stream<List<StudentProgress>> watchAllStudentProgress() {
    return _db
        .collection(AppConstants.progressCollection)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(StudentProgress.fromFirestore).toList());
  }

  Stream<List<Lesson>> watchLessons(String contentOwnerId) {
    final query = contentOwnerId.isEmpty
        ? _db.collection(AppConstants.lessonsCollection).orderBy('order')
        : _db
            .collection(AppConstants.lessonsCollection)
            .where('teacherId', isEqualTo: contentOwnerId)
            .orderBy('order');
    return query.snapshots().noticeErrors().map(
          (snap) => snap.docs.map(Lesson.fromFirestore).toList(),
        );
  }

  /// Live map of ownerId → lessons for centre-wide admin views (per-teacher model).
  Stream<Map<String, List<Lesson>>> watchLessonsByOwnerIds(
    Iterable<String> ownerIds,
  ) {
    final ids = ownerIds.where((id) => id.isNotEmpty).toSet().toList()..sort();
    if (ids.isEmpty) {
      return Stream.value(const {});
    }

    late StreamController<Map<String, List<Lesson>>> controller;
    final cache = <String, List<Lesson>>{};
    final subs = <StreamSubscription<List<Lesson>>>[];

    void emit() {
      if (!controller.isClosed) {
        controller.add(Map<String, List<Lesson>>.from(cache));
      }
    }

    controller = StreamController<Map<String, List<Lesson>>>(
      onListen: () {
        for (final id in ids) {
          cache[id] = const [];
          subs.add(
            watchLessons(id).listen(
              (lessons) {
                cache[id] = lessons;
                emit();
              },
              onError: controller.addError,
            ),
          );
        }
        emit();
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }

  Future<Lesson?> getLesson(String lessonId) async {
    final doc = await _db
        .collection(AppConstants.lessonsCollection)
        .doc(lessonId)
        .get();
    if (!doc.exists) return null;
    return Lesson.fromFirestore(doc);
  }

  Stream<List<Exercise>> watchAllExercises() {
    return _db
        .collection(AppConstants.exercisesCollection)
        .snapshots().noticeErrors()
        .map((snap) {
      final exercises = snap.docs.map(Exercise.fromFirestore).toList();
      exercises.sort(FirestoreService._compareExercisesByTitle);
      return exercises;
    });
  }

  Stream<List<Exercise>> watchExercises(String contentOwnerId) {
    if (contentOwnerId.isEmpty) {
      return watchAllExercises();
    }
    return _db
        .collection(AppConstants.exercisesCollection)
        .where('teacherId', isEqualTo: contentOwnerId)
        .snapshots().noticeErrors()
        .map((snap) {
      final exercises = snap.docs.map(Exercise.fromFirestore).toList();
      exercises.sort(FirestoreService._compareExercisesByTitle);
      return exercises;
    });
  }

  Future<Exercise?> getExercise(String exerciseId) async {
    final doc = await _db
        .collection(AppConstants.exercisesCollection)
        .doc(exerciseId)
        .get();
    if (!doc.exists) return null;
    return Exercise.fromFirestore(doc);
  }

  Future<String> createExercise({
    required String teacherId,
    required String title,
    required String instructions,
    required List<ExerciseQuestion> questions,
    ExerciseType type = ExerciseType.multipleChoice,
    List<String> matchingOptions = const [],
    String passage = '',
    required String level,
    ExerciseSkillCategory skillCategory = ExerciseSkillCategory.reading,
    bool isPublished = true,
  }) async {
    ExerciseAuthoringPlatform.ensureWeb();
    if (!await _currentUserIsAdmin()) {
      throw ExerciseAuthoringPlatformException(
        ExerciseAuthoringPlatform.adminOnlyMessage,
      );
    }

    final doc = await _db.collection(AppConstants.exercisesCollection).add({
      'title': title.trim(),
      'instructions': instructions.trim(),
      'teacherId': teacherId,
      'type': type.value,
      if (matchingOptions.isNotEmpty) 'matchingOptions': matchingOptions,
      if (passage.trim().isNotEmpty) 'passage': passage.trim(),
      'level': level.trim(),
      'skillCategory': skillCategory.value,
      'isPublished': isPublished,
      'questions': questions.map((q) => q.toMap(type)).toList(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Creates or updates a package: an exercise whose questions are bank
  /// worksheets and single bank questions. Returns the exercise id.
  Future<String> saveExercisePackage({
    String? exerciseId,
    required String teacherId,
    required String title,
    required String instructions,
    required String level,
    required List<String> bankSheets,
    required List<String> bankQuestionIds,
    required bool isPublished,
    ExerciseSkillCategory skillCategory = ExerciseSkillCategory.reading,
    int? timeLimitMinutes,
  }) async {
    await _ensureCanManagePackages(
      exerciseIds: [if (exerciseId != null) exerciseId],
      newTeacherId: teacherId,
    );
    final data = <String, dynamic>{
      'title': title.trim(),
      'instructions': instructions.trim(),
      'level': level.trim(),
      'skillCategory': skillCategory.value,
      'isPublished': isPublished,
      'bankSheets': bankSheets,
      'bankQuestionIds': bankQuestionIds,
      // A package keeps no questions of its own.
      'questions': const [],
      'type': ExerciseType.multipleChoice.value,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final col = _db.collection(AppConstants.exercisesCollection);
    if (exerciseId == null) {
      final doc = await col.add({
        ...data,
        if (timeLimitMinutes != null) 'timeLimitMinutes': timeLimitMinutes,
        'teacherId': teacherId,
        'order': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return doc.id;
    }
    await col.doc(exerciseId).update({
      ...data,
      'timeLimitMinutes': timeLimitMinutes ?? FieldValue.delete(),
    });
    return exerciseId;
  }

  Future<void> updateExercise({
    required String exerciseId,
    required String title,
    required String instructions,
    required List<ExerciseQuestion> questions,
    ExerciseType type = ExerciseType.multipleChoice,
    List<String> matchingOptions = const [],
    String passage = '',
    required String level,
    ExerciseSkillCategory skillCategory = ExerciseSkillCategory.reading,
    required bool isPublished,
  }) async {
    ExerciseAuthoringPlatform.ensureWeb();
    if (!await _currentUserIsAdmin()) {
      throw ExerciseAuthoringPlatformException(
        ExerciseAuthoringPlatform.adminOnlyMessage,
      );
    }

    final data = <String, dynamic>{
      'title': title.trim(),
      'instructions': instructions.trim(),
      'type': type.value,
      'isPublished': isPublished,
      'questions': questions.map((q) => q.toMap(type)).toList(),
      if (matchingOptions.isNotEmpty) 'matchingOptions': matchingOptions,
      'passage': passage.trim(),
      'level': level.trim(),
      'skillCategory': skillCategory.value,
      'termNumber': FieldValue.delete(),
    };
    await _db
        .collection(AppConstants.exercisesCollection)
        .doc(exerciseId)
        .update(data);
  }

  /// Publishes or unpublishes several exercises at once (Exercises table
  /// bulk action). Unpublished exercises disappear from students' lists.
  Future<void> setExercisesPublished(
    Iterable<String> exerciseIds,
    bool published,
  ) async {
    final ids = exerciseIds.toSet().toList();
    await _ensureCanManagePackages(exerciseIds: ids);
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(chunkSize)) {
        batch.update(
          _db.collection(AppConstants.exercisesCollection).doc(id),
          {'isPublished': published},
        );
      }
      await batch.commit();
    }
  }

  Future<void> deleteExercise(String exerciseId) async {
    await _ensureCanManagePackages(exerciseIds: [exerciseId]);

    final assignments = await _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .where('exerciseId', isEqualTo: exerciseId)
        .get();
    final batch = _db.batch();
    for (final doc in assignments.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(
      _db.collection(AppConstants.exercisesCollection).doc(exerciseId),
    );
    await batch.commit();
  }

  Stream<List<ExerciseAssignment>> watchAssignmentsForExercise(
    String exerciseId,
  ) {
    return _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .where('exerciseId', isEqualTo: exerciseId)
        .snapshots().noticeErrors()
        .map(
          (snap) => snap.docs.map(ExerciseAssignment.fromFirestore).toList(),
        );
  }

  Stream<List<ExerciseAssignment>> watchAssignmentsForStudent(
    String studentId,
  ) {
    if (_isSampleStudent(studentId)) {
      return watchSampleHomework(studentId)
          .map((list) => [for (final a in list) a.assignment]);
    }
    return _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map(
          (snap) => snap.docs.map(ExerciseAssignment.fromFirestore).toList(),
        );
  }

  /// The exercises a student may open: only the published ones assigned to
  /// them (directly or through a level), sorted by title. Since 2026-11-09
  /// nothing is open to a whole HSK level any more.
  Stream<List<Exercise>> watchAvailableExercisesForStudent(AppUser student) {
    return watchAssignedExercisesForStudent(student.uid).map((assigned) {
      final available = assigned.map((a) => a.exercise).toList();
      available.sort(FirestoreService._compareExercisesByTitle);
      return available;
    });
  }

  Future<bool> canStudentAccessExercise({
    required String exerciseId,
    required AppUser student,
  }) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null || !exercise.isPublished) return false;
    // Query the student's own assignments (allowed by the rules) instead of
    // reading one assignment doc: a missing doc would be a denied read.
    final mine = await watchAssignmentsForStudent(student.uid).first;
    return mine.any((a) => a.exerciseId == exerciseId);
  }

  Stream<List<StudentAssignedExercise>> watchAssignedExercisesForStudent(
    String studentId,
  ) {
    if (_isSampleStudent(studentId)) return watchSampleHomework(studentId);
    return watchAssignmentsForStudent(studentId).asyncMap(
      (assignments) async {
        final assigned = <StudentAssignedExercise>[];
        for (final assignment in assignments) {
          final exercise = await getExercise(assignment.exerciseId);
          if (exercise != null && exercise.isPublished) {
            assigned.add(
              StudentAssignedExercise(
                exercise: exercise,
                assignment: assignment,
              ),
            );
          }
        }
        return assigned;
      },
    );
  }

  /// In a preview that stands for nobody, the "student" on screen is the
  /// preview account itself; for a real student it is that student's uid.
  bool _isSampleStudent(String studentId) =>
      _preview && studentId.isNotEmpty && studentId == _auth.currentUser?.uid;

  /// Owner 2026-12-22: the homework list of the preview's sample student,
  /// who has no real homework: the newest published packages of the level the
  /// admin chose. HSK Simulation is left out because it is never given as
  /// homework.
  Stream<List<StudentAssignedExercise>> watchSampleHomework(String studentId) {
    late final level = _db
        .collection(AppConstants.usersCollection)
        .doc(studentId)
        .get()
        .then((doc) => doc.data()?['level'] as String?);
    return _db
        .collection(AppConstants.exercisesCollection)
        .where('listPublished', isEqualTo: true)
        .orderBy('listAt', descending: true)
        .limit(sampleHomeworkRead)
        .snapshots().noticeErrors()
        .asyncMap((snap) async => sampleHomework(
              [
                for (final d in snap.docs)
                  if (d.data()['listCategory'] !=
                      ExerciseCategory.hskSimulation.value)
                    Exercise.fromFirestore(d),
              ],
              studentId,
              level: await level,
            ));
  }

  Stream<List<ExerciseAssignment>> watchRecentExerciseAssignments() {
    return _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .where('assignedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(FirestoreService._dashboardCutoff()))
        .snapshots().noticeErrors('recent assignments')
        .map((snap) => snap.docs.map(ExerciseAssignment.fromFirestore).toList());
  }

  Stream<List<ExerciseResult>> watchRecentExerciseResults() {
    return _db
        .collection(AppConstants.exerciseResultsCollection)
        .where('submittedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(FirestoreService._dashboardCutoff()))
        .snapshots().noticeErrors('recent results')
        .map((snap) => snap.docs.map(ExerciseResult.fromFirestore).toList());
  }

  Stream<List<ExerciseAssignment>> watchAllExerciseAssignments() {
    return _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .snapshots().noticeErrors()
        .map(
          (snap) => snap.docs.map(ExerciseAssignment.fromFirestore).toList(),
        );
  }

  Stream<List<ExerciseResult>> watchAllExerciseResults() {
    return _db
        .collection(AppConstants.exerciseResultsCollection)
        .snapshots().noticeErrors()
        .map(
          (snap) => snap.docs.map(ExerciseResult.fromFirestore).toList(),
        );
  }

  Future<bool> isExerciseAssignedToStudent({
    required String exerciseId,
    required String studentId,
  }) async {
    final doc = await _db
        .collection(AppConstants.exerciseAssignmentsCollection)
        .doc(ExerciseAssignment.docId(exerciseId, studentId))
        .get();
    return doc.exists;
  }

  /// Makes the assignments of one exercise match the Assign window: [added]
  /// students get it, [dateChanged] ones only a new due date (`assignedAt`
  /// stays), [removed] ones lose it. [dueDate] null = no due date.
  Future<void> saveExerciseAssignments({
    required String exerciseId,
    required String teacherId,
    Iterable<String> added = const [],
    Iterable<String> dateChanged = const [],
    Iterable<String> removed = const [],
    DateTime? dueDate,
  }) async {
    final col = _db.collection(AppConstants.exerciseAssignmentsCollection);
    DocumentReference<Map<String, dynamic>> ref(String studentId) =>
        col.doc(ExerciseAssignment.docId(exerciseId, studentId));
    final due = dueDate == null
        ? FieldValue.delete()
        : Timestamp.fromDate(
            DateTime(dueDate.year, dueDate.month, dueDate.day, 23, 59, 59));
    final ops = <void Function(WriteBatch)>[
      for (final id in added.toSet())
        (b) => b.set(
              ref(id),
              {
                'exerciseId': exerciseId,
                'studentId': id,
                'teacherId': teacherId,
                'assignedAt': FieldValue.serverTimestamp(),
                'dueDate': due,
              },
              SetOptions(merge: true),
            ),
      for (final id in dateChanged.toSet())
        (b) => b.update(ref(id), {'dueDate': due}),
      for (final id in removed.toSet()) (b) => b.delete(ref(id)),
    ];
    await _commitInBatches(ops);
  }

  // Firestore batches cap at 500 writes.
  Future<void> _commitInBatches(List<void Function(WriteBatch)> ops) async {
    for (var i = 0; i < ops.length; i += 400) {
      final batch = _db.batch();
      for (final op in ops.sublist(i, math.min(i + 400, ops.length))) {
        op(batch);
      }
      await batch.commit();
    }
  }

  // ---------------------------------------------------------------- Levels

  Stream<List<ExerciseLevel>> watchExerciseLevels() => _db
      .collection(AppConstants.exerciseLevelsCollection)
      .orderBy('name')
      .snapshots().noticeErrors()
      .map((snap) => snap.docs.map(ExerciseLevel.fromFirestore).toList());

  Future<ExerciseLevel?> getExerciseLevel(String id) async {
    final doc = await _db
        .collection(AppConstants.exerciseLevelsCollection)
        .doc(id)
        .get();
    return doc.exists ? ExerciseLevel.fromFirestore(doc) : null;
  }

  /// Creates or updates a level, then makes the assignments match it: one
  /// `exercise_assignments` doc per (exercise, student) tagged `levelId`.
  /// Returns the level id.
  Future<String> saveExerciseLevel(
    ExerciseLevel level, {
    required String teacherId,
  }) async {
    final col = _db.collection(AppConstants.exerciseLevelsCollection);
    final ref = level.id.isEmpty ? col.doc() : col.doc(level.id);
    await ref.set({
      ...level.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (level.id.isEmpty) 'createdAt': FieldValue.serverTimestamp(),
      if (level.id.isEmpty) 'createdBy': teacherId,
    }, SetOptions(merge: true));
    await _syncLevelAssignments(
      levelId: ref.id,
      exerciseIds: level.exerciseIds,
      studentIds: level.studentIds,
      teacherId: teacherId,
    );
    return ref.id;
  }

  /// Deletes the level and every assignment it created.
  Future<void> deleteExerciseLevel(String levelId) async {
    await _syncLevelAssignments(
      levelId: levelId,
      exerciseIds: const [],
      studentIds: const [],
      teacherId: '',
    );
    await _db
        .collection(AppConstants.exerciseLevelsCollection)
        .doc(levelId)
        .delete();
  }

  Future<void> _syncLevelAssignments({
    required String levelId,
    required List<String> exerciseIds,
    required List<String> studentIds,
    required String teacherId,
  }) async {
    final assignments =
        _db.collection(AppConstants.exerciseAssignmentsCollection);
    final existing =
        await assignments.where('levelId', isEqualTo: levelId).get();
    final existingIds = {for (final d in existing.docs) d.id};
    final desired = <String, Map<String, dynamic>>{
      for (final e in exerciseIds)
        for (final st in studentIds)
          ExerciseAssignment.docId(e, st): {
            'exerciseId': e,
            'studentId': st,
            'teacherId': teacherId,
            'levelId': levelId,
          },
    };

    final ops = <void Function(WriteBatch)>[];
    for (final entry in desired.entries) {
      if (existingIds.contains(entry.key)) continue;
      ops.add((b) => b.set(
            assignments.doc(entry.key),
            {...entry.value, 'assignedAt': FieldValue.serverTimestamp()},
            SetOptions(merge: true),
          ));
    }
    for (final id in existingIds) {
      if (desired.containsKey(id)) continue;
      ops.add((b) => b.delete(assignments.doc(id)));
    }
    await _commitInBatches(ops);
  }

  /// Quiz attempts for one student (transcript). Sorted client-side so no
  /// composite index is needed.
  Stream<List<QuizResult>> watchStudentQuizResults(String studentId) {
    if (studentId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.quizResultsCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map((snap) {
      final results = snap.docs.map(QuizResult.fromFirestore).toList();
      results.sort((a, b) {
        final aAt = a.submittedAt ?? DateTime(1970);
        final bAt = b.submittedAt ?? DateTime(1970);
        return bAt.compareTo(aAt);
      });
      return results;
    });
  }

  Stream<List<ExerciseResult>> watchStudentExerciseResults(String studentId) {
    return _db
        .collection(AppConstants.exerciseResultsCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map(
          (snap) => snap.docs.map(ExerciseResult.fromFirestore).toList(),
        );
  }

  /// The student's mistakes list, kept by the scoring functions (no
  /// document yet = empty).
  Stream<ExerciseMistakes> watchExerciseMistakes(String uid) => _db
      .collection(AppConstants.exerciseMistakesCollection)
      .doc(uid)
      .snapshots()
      .noticeErrors('mistakes')
      .map(ExerciseMistakes.fromFirestore);

  Stream<List<StudentProgress>> watchStudentProgress(String studentId) {
    return _db
        .collection(AppConstants.progressCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(StudentProgress.fromFirestore).toList());
  }

  Future<void> markLessonComplete({
    required String studentId,
    required String lessonId,
    int? score,
  }) async {
    final existing = await _db
        .collection(AppConstants.progressCollection)
        .where('studentId', isEqualTo: studentId)
        .where('lessonId', isEqualTo: lessonId)
        .limit(1)
        .get();

    final data = StudentProgress(
      id: existing.docs.isNotEmpty ? existing.docs.first.id : '',
      studentId: studentId,
      lessonId: lessonId,
      completed: true,
      score: score,
      completedAt: DateTime.now(),
    ).toMap();

    if (existing.docs.isNotEmpty) {
      await existing.docs.first.reference.update(data);
    } else {
      await _db.collection(AppConstants.progressCollection).add(data);
    }
  }

  Future<Quiz?> getQuizForLesson(String lessonId) async {
    final snap = await _db
        .collection(AppConstants.quizzesCollection)
        .where('lessonId', isEqualTo: lessonId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return Quiz.fromFirestore(snap.docs.first);
  }

  Future<void> saveQuizResult({
    required String studentId,
    required String quizId,
    required String lessonId,
    required int score,
  }) async {
    await _db.collection(AppConstants.quizResultsCollection).add({
      'studentId': studentId,
      'quizId': quizId,
      'lessonId': lessonId,
      'score': score,
      'submittedAt': FieldValue.serverTimestamp(),
    });
    await markLessonComplete(
      studentId: studentId,
      lessonId: lessonId,
      score: score,
    );
  }

  /// Build 9 Then list: a student's exercise results, newest first, in
  /// [range] (index studentId + submittedAt desc, exists).
  Query<Map<String, dynamic>> studentResultsQuery(String studentId, DateRangeSel range) =>
      applyDateRange(
          _db
              .collection(AppConstants.exerciseResultsCollection)
              .where('studentId', isEqualTo: studentId)
              .orderBy('submittedAt', descending: true),
          'submittedAt',
          range);

  /// Attempts and average score in the range, and the best score ever
  /// (server aggregations; index studentId + score desc). An attempt that
  /// waits for marking counts as an attempt, not in the scores: old results
  /// have no status, so those few are read and taken out here.
  Future<({int attempts, int? average, int? best})> studentResultStats(
      String studentId, DateRangeSel range) async {
    final agg = await studentResultsQuery(studentId, range)
        .aggregate(count(), average('score'))
        .get();
    final mine = _db
        .collection(AppConstants.exerciseResultsCollection)
        .where('studentId', isEqualTo: studentId);
    final waiting = [
      for (final d in (await mine
              .where('status', isEqualTo: 'pending_marking')
              .get())
          .docs)
        ExerciseResult.fromFirestore(d),
    ];
    final top = await mine
        .orderBy('score', descending: true)
        .limit(waiting.length + 1)
        .get();
    final attempts = agg.count ?? 0;
    return (
      attempts: attempts,
      average: ExerciseUtils.averageWithoutWaiting(
        attempts: attempts,
        average: agg.getAverage('score'),
        waiting: waiting.where((r) =>
            range.isAll ||
            (r.submittedAt != null && range.containsInstant(r.submittedAt!))),
      ),
      best: ExerciseUtils.resultStats(top.docs.map(ExerciseResult.fromFirestore))
          .best,
    );
  }

  // ---------------------------------------------------------------------------
  // Gradebook (Tier 2 · Phase 1)
  // ---------------------------------------------------------------------------

  /// All grades a teacher owns, newest first — uses the composite index on
  /// (teacherId, createdAt DESC). Powers the teacher gradebook and the
  /// "grades pending" dashboard count (filter client-side by status).
  Stream<List<Grade>> watchTeacherGrades(String teacherId) {
    if (teacherId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.gradesCollection)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('createdAt', descending: true)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(Grade.fromFirestore).toList());
  }

  /// A teacher's pending grades (assessments awaiting a score).
  Stream<List<Grade>> watchTeacherPendingGrades(String teacherId) {
    return watchTeacherGrades(teacherId).map(
      (grades) => grades.where((g) => g.isPending).toList(),
    );
  }

  /// Grades for one student — student self-view or parent/staff scoped view.
  /// Uses the composite index on (studentId, createdAt DESC).
  Stream<List<Grade>> watchStudentGrades(String studentId) {
    if (studentId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.gradesCollection)
        .where('studentId', isEqualTo: studentId)
        .orderBy('createdAt', descending: true)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(Grade.fromFirestore).toList());
  }

  /// Creates a gradebook entry. A [score] of null records a *pending*
  /// assessment; a non-null score records it as *graded* with a derived
  /// letter grade.
  Future<String> createGrade({
    required String studentId,
    required String teacherId,
    required String title,
    required GradeCategory category,
    num? score,
    String? classSessionId,
  }) async {
    final uid = _auth.currentUser?.uid ?? teacherId;
    final graded = score != null;
    final data = <String, dynamic>{
      'studentId': studentId,
      'teacherId': teacherId,
      'title': title.trim(),
      'category': category.value,
      'status': graded ? GradeStatus.graded.value : GradeStatus.pending.value,
      'gradedBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
      if (classSessionId != null && classSessionId.isNotEmpty)
        'classSessionId': classSessionId,
      if (graded) ...{
        'score': score,
        'letterGrade': GradeUtils.letterGradeFor(score),
        'gradedAt': FieldValue.serverTimestamp(),
      },
    };
    final doc = await _db.collection(AppConstants.gradesCollection).add(data);
    return doc.id;
  }

  /// Fills (or updates) a grade's score, flipping it to *graded* and deriving
  /// the letter grade.
  Future<void> setGradeScore({
    required String gradeId,
    required num score,
  }) async {
    await _db.collection(AppConstants.gradesCollection).doc(gradeId).update({
      'score': score,
      'letterGrade': GradeUtils.letterGradeFor(score),
      'status': GradeStatus.graded.value,
      'gradedBy': _auth.currentUser?.uid,
      'gradedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Updates the editable metadata of a grade (title/category).
  Future<void> updateGradeMeta({
    required String gradeId,
    required String title,
    required GradeCategory category,
  }) async {
    await _db.collection(AppConstants.gradesCollection).doc(gradeId).update({
      'title': title.trim(),
      'category': category.value,
    });
  }

  Future<void> deleteGrade(String gradeId) async {
    await _db.collection(AppConstants.gradesCollection).doc(gradeId).delete();
  }

  // ---------------------------------------------------------------------------
  // Quizzes (authoring)
  // ---------------------------------------------------------------------------

  Stream<List<Quiz>> watchQuizzesForTeacher(String teacherId) {
    if (teacherId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.quizzesCollection)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(Quiz.fromFirestore).toList());
  }

  Future<String> createQuiz(Quiz quiz) async {
    final doc = await _db.collection(AppConstants.quizzesCollection).add({
      'lessonId': quiz.lessonId,
      'title': quiz.title,
      'teacherId': quiz.teacherId,
      'questions': quiz.questions
          .map(
            (q) => {
              'question': q.question,
              'options': q.options,
              'correctIndex': q.correctIndex,
              if (q.imageUrl != null && q.imageUrl!.isNotEmpty)
                'imageUrl': q.imageUrl,
              if (q.audioUrl != null && q.audioUrl!.isNotEmpty)
                'audioUrl': q.audioUrl,
            },
          )
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> updateQuiz(Quiz quiz) async {
    await _db.collection(AppConstants.quizzesCollection).doc(quiz.id).update({
      'lessonId': quiz.lessonId,
      'title': quiz.title,
      'teacherId': quiz.teacherId,
      'questions': quiz.questions
          .map(
            (q) => {
              'question': q.question,
              'options': q.options,
              'correctIndex': q.correctIndex,
              if (q.imageUrl != null && q.imageUrl!.isNotEmpty)
                'imageUrl': q.imageUrl,
              if (q.audioUrl != null && q.audioUrl!.isNotEmpty)
                'audioUrl': q.audioUrl,
            },
          )
          .toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteQuiz(String quizId) async {
    await _db.collection(AppConstants.quizzesCollection).doc(quizId).delete();
  }

  // ---------------------------------------------------------------------------
  // Materials repository (Tier 3 · Phase 3)
  // ---------------------------------------------------------------------------

  /// All materials owned by [ownerId] (staff view). Sorted newest-first.
  Stream<List<MaterialItem>> watchMaterials(String ownerId) {
    if (ownerId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.materialsCollection)
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(MaterialItem.fromFirestore).toList());
  }

  /// Published materials for [ownerId] (student/parent view). Uses the
  /// composite index on (ownerId, status, createdAt DESC).
  Stream<List<MaterialItem>> watchPublishedMaterials(String ownerId) {
    if (ownerId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.materialsCollection)
        .where('ownerId', isEqualTo: ownerId)
        .where('status', isEqualTo: 'published')
        .orderBy('createdAt', descending: true)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(MaterialItem.fromFirestore).toList());
  }

  Future<String> createMaterial(MaterialItem material) async {
    final doc = await _db.collection(AppConstants.materialsCollection).add({
      ...material.toMap(),
      'createdBy': _auth.currentUser?.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> updateMaterial(MaterialItem material) async {
    await _db
        .collection(AppConstants.materialsCollection)
        .doc(material.id)
        .update(material.toMap());
  }

  Future<void> deleteMaterial(String id) async {
    await _db.collection(AppConstants.materialsCollection).doc(id).delete();
  }

  // ---------------------------------------------------------------------------
  // Semester evaluations (Tier 3 · Phase 4)
  // ---------------------------------------------------------------------------

  /// Evaluations a teacher owns (management view).
  Stream<List<Evaluation>> watchTeacherEvaluations(String teacherId) {
    if (teacherId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.evaluationsCollection)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots().noticeErrors()
        .map((snap) => _sortedEvaluations(snap));
  }

  /// A student's evaluations. For self/parent views pass [publishedOnly] true
  /// (rules also enforce this); staff can see drafts.
  Stream<List<Evaluation>> watchStudentEvaluations(
    String studentId, {
    bool publishedOnly = false,
  }) {
    if (studentId.isEmpty) return Stream.value(const []);
    var query = _db
        .collection(AppConstants.evaluationsCollection)
        .where('studentId', isEqualTo: studentId);
    if (publishedOnly) {
      query = query.where('status', isEqualTo: 'published');
    }
    return query.snapshots().noticeErrors().map(_sortedEvaluations);
  }

  List<Evaluation> _sortedEvaluations(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    final list = snap.docs.map(Evaluation.fromFirestore).toList();
    list.sort((a, b) {
      final aAt = a.updatedAt ?? a.createdAt ?? DateTime(1970);
      final bAt = b.updatedAt ?? b.createdAt ?? DateTime(1970);
      return bAt.compareTo(aAt);
    });
    return list;
  }

  Future<String> createEvaluation(Evaluation evaluation) async {
    final doc = await _db.collection(AppConstants.evaluationsCollection).add({
      ...evaluation.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> updateEvaluation(Evaluation evaluation) async {
    await _db
        .collection(AppConstants.evaluationsCollection)
        .doc(evaluation.id)
        .update({
      ...evaluation.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteEvaluation(String id) async {
    await _db.collection(AppConstants.evaluationsCollection).doc(id).delete();
  }
}

/// How many published exercises are read to find [sampleHomeworkShown].
const sampleHomeworkRead = 100;
const sampleHomeworkShown = 8;

/// [newest] as homework of [studentId], at most [sampleHomeworkShown].
/// Old-format exercises are skipped: they cannot be opened any more. Only
/// those of [level]; when that level has none yet, any level is better than
/// an empty page.
List<StudentAssignedExercise> sampleHomework(
    List<Exercise> newest, String studentId,
    {String? level}) {
  final open = newest.where((e) => e.isPublished && e.isPackage).toList();
  final hsk = LevelUtils.normalizeHskLevel(level);
  final own = open
      .where((e) => hsk != null && LevelUtils.normalizeHskLevel(e.level) == hsk)
      .toList();
  return [
    for (final e in (own.isEmpty ? open : own).take(sampleHomeworkShown))
      StudentAssignedExercise(
        exercise: e,
        assignment: ExerciseAssignment(
          id: ExerciseAssignment.docId(e.id, studentId),
          exerciseId: e.id,
          studentId: studentId,
          teacherId: e.teacherId,
          assignedAt: e.createdAt,
        ),
      ),
  ];
}
