part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. Class sessions, attendance and booking.
/// Same library as the service, so call sites are unchanged.
extension FirestoreServiceClassesData on FirestoreService {

  /// Owner 2026-12-16: staff record how long a student stayed (null = the
  /// whole class). Only a record: no voucher field is touched.
  Future<void> setMinutesAttended(String recordId, int? minutes) => _db
      .collection(AppConstants.attendanceCollection)
      .doc(recordId)
      .update({'minutesAttended': minutes ?? FieldValue.delete()});

  /// Owner 2026-12-16: the admin Class page. Classes from the last
  /// [days] days up to today; the page sorts out what is running now and
  /// what still needs concluding.
  Stream<List<ClassSession>> watchClassesToFollow({int days = 30}) {
    final today = DateTime.now();
    return _db
        .collection(AppConstants.classSessionsCollection)
        .where('sessionDate',
            isGreaterThanOrEqualTo:
                FirestoreService.sessionDateKey(today.subtract(Duration(days: days))))
        .where('sessionDate', isLessThanOrEqualTo: FirestoreService.sessionDateKey(today))
        .snapshots()
        .noticeErrors('classes to follow')
        .map((snap) => snap.docs.map(ClassSession.fromFirestore).toList());
  }

  Stream<List<AttendanceRecord>> watchRecentAttendance() {
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('sessionDate',
            isGreaterThanOrEqualTo: FirestoreService.sessionDateKey(FirestoreService._dashboardCutoff()))
        .snapshots().noticeErrors('recent attendance')
        .map((snap) {
      final records = snap.docs.map(AttendanceRecord.fromFirestore).toList();
      records.sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
      return records;
    });
  }

  Stream<List<ClassSession>> watchRecentClassSessions() {
    return _db
        .collection(AppConstants.classSessionsCollection)
        .where('sessionDate',
            isGreaterThanOrEqualTo: FirestoreService.sessionDateKey(FirestoreService._dashboardCutoff()))
        .snapshots().noticeErrors('recent sessions')
        .map((snap) => snap.docs.map(ClassSession.fromFirestore).toList());
  }

  Stream<List<ClassSession>> watchAllClassSessions() {
    return _db
        .collection(AppConstants.classSessionsCollection)
        .snapshots().noticeErrors()
        .map((snap) {
      final sessions = snap.docs.map(ClassSession.fromFirestore).toList();
      sessions.sort((a, b) {
        final byDate = b.sessionDate.compareTo(a.sessionDate);
        if (byDate != 0) return byDate;
        return a.startMinutes.compareTo(b.startMinutes);
      });
      return sessions;
    });
  }

  /// Sessions for one teacher — uses the composite index on
  /// (teacherId, sessionDate DESC, startMinutes ASC).
  Stream<List<ClassSession>> watchTeacherSessions(String teacherId) {
    if (teacherId.isEmpty) {
      return Stream.value(const []);
    }
    return _db
        .collection(AppConstants.classSessionsCollection)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('sessionDate', descending: true)
        .orderBy('startMinutes')
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(ClassSession.fromFirestore).toList());
  }

  /// Owner 2026-11-23: the sessions a teacher teaches, as main teacher or
  /// as helper (`coTeacherIds`). For teacher screens only; parents and
  /// students keep [watchTeacherSessions].
  Stream<List<ClassSession>> watchMyTeachingSessions(String uid) {
    if (uid.isEmpty) return Stream.value(const []);
    final helped = _db
        .collection(AppConstants.classSessionsCollection)
        .where('coTeacherIds', arrayContains: uid)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(ClassSession.fromFirestore).toList());
    late final StreamController<List<ClassSession>> out;
    List<ClassSession> own = const [];
    List<ClassSession> help = const [];
    var gotOwn = false;
    final subs = <StreamSubscription<List<ClassSession>>>[];
    void emit() {
      if (!gotOwn) return;
      final byId = {for (final s in [...own, ...help]) s.id: s};
      final list = byId.values.toList()
        ..sort((a, b) {
          final d = b.sessionDate.compareTo(a.sessionDate);
          return d != 0 ? d : a.startMinutes.compareTo(b.startMinutes);
        });
      out.add(list);
    }

    out = StreamController<List<ClassSession>>(
      onListen: () {
        subs.add(watchTeacherSessions(uid).listen((v) {
          own = v;
          gotOwn = true;
          emit();
        }, onError: out.addError));
        // A failing helper query (old rules) must not hide the own classes.
        subs.add(helped.listen((v) {
          help = v;
          emit();
        }, onError: (_) {}));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  /// Sessions across several teachers (parent calendar spanning children).
  Stream<List<ClassSession>> watchSessionsByTeacherIds(
    Iterable<String> teacherIds,
  ) {
    final ids = teacherIds.where((id) => id.isNotEmpty).toSet().toList()
      ..sort();
    if (ids.isEmpty) return Stream.value(const []);
    if (ids.length == 1) return watchTeacherSessions(ids.first);

    late StreamController<List<ClassSession>> controller;
    final cache = <String, List<ClassSession>>{
      for (final id in ids) id: const []
    };
    final subs = <StreamSubscription<List<ClassSession>>>[];

    void emit() {
      if (controller.isClosed) return;
      final merged = <String, ClassSession>{};
      for (final list in cache.values) {
        for (final s in list) {
          merged[s.id] = s;
        }
      }
      final sessions = merged.values.toList()
        ..sort((a, b) {
          final byDate = b.sessionDate.compareTo(a.sessionDate);
          if (byDate != 0) return byDate;
          return a.startMinutes.compareTo(b.startMinutes);
        });
      controller.add(sessions);
    }

    controller = StreamController<List<ClassSession>>(
      onListen: () {
        for (final id in ids) {
          subs.add(
            watchTeacherSessions(id).listen(
              (sessions) {
                cache[id] = sessions;
                emit();
              },
              onError: controller.addError,
            ),
          );
        }
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }

  Stream<List<ClassSession>> watchOpenSessions({String? teacherId}) {
    final stream = (teacherId == null || teacherId.isEmpty)
        ? watchAllClassSessions()
        : watchTeacherSessions(teacherId);
    return stream.map(
      (sessions) => sessions.where((s) => s.isOpen && !s.isConcluded).toList(),
    );
  }

  /// Owner 2026-11-24: the class detail page follows the session live.
  Stream<ClassSession?> watchClassSession(String sessionId) => _db
      .collection(AppConstants.classSessionsCollection)
      .doc(sessionId)
      .snapshots().noticeErrors()
      .map((d) => d.exists ? ClassSession.fromFirestore(d) : null);

  Future<ClassSession?> getClassSession(String sessionId) async {
    final doc = await _db
        .collection(AppConstants.classSessionsCollection)
        .doc(sessionId)
        .get();
    if (!doc.exists) return null;
    return ClassSession.fromFirestore(doc);
  }

  Future<String> createClassSession({
    required String teacherId,
    required DateTime date,
    required String sessionTitle,
    required int startMinutes,
    required int endMinutes,
    required int capacity,
    bool isOpen = true,
    SessionMode? mode,
    String? room,
    RegistrationState? registrationState,
  }) async {
    final title = sessionTitle.trim().isEmpty
        ? FirestoreService.formatTimeRangeMinutes(startMinutes, endMinutes)
        : sessionTitle.trim();

    final doc = await _db.collection(AppConstants.classSessionsCollection).add({
      'teacherId': teacherId,
      'sessionDate': FirestoreService.sessionDateKey(date),
      'sessionTitle': title,
      'startMinutes': startMinutes,
      'endMinutes': endMinutes,
      'capacity': capacity,
      'isOpen': isOpen,
      'isConcluded': false,
      if (mode != null) 'mode': mode.value,
      if (room != null && room.trim().isNotEmpty) 'room': room.trim(),
      if (registrationState != null)
        'registrationState': registrationState.value,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> updateClassSession({
    required String sessionId,
    required DateTime date,
    required String sessionTitle,
    required int startMinutes,
    required int endMinutes,
    required int capacity,
    required bool isOpen,
    SessionMode? mode,
    String? room,
    RegistrationState? registrationState,
  }) async {
    final title = sessionTitle.trim().isEmpty
        ? FirestoreService.formatTimeRangeMinutes(startMinutes, endMinutes)
        : sessionTitle.trim();

    await _db
        .collection(AppConstants.classSessionsCollection)
        .doc(sessionId)
        .update({
      'sessionDate': FirestoreService.sessionDateKey(date),
      'sessionTitle': title,
      'startMinutes': startMinutes,
      'endMinutes': endMinutes,
      'capacity': capacity,
      'isOpen': isOpen,
      'mode': mode?.value ?? FieldValue.delete(),
      'room': (room != null && room.trim().isNotEmpty)
          ? room.trim()
          : FieldValue.delete(),
      'registrationState': registrationState?.value ?? FieldValue.delete(),
    });
  }

  Future<void> deleteClassSession(String sessionId) async {
    final batch = _db.batch();
    final attendance = await _db
        .collection(AppConstants.attendanceCollection)
        .where('sessionId', isEqualTo: sessionId)
        .get();
    for (final doc in attendance.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(
      _db.collection(AppConstants.classSessionsCollection).doc(sessionId),
    );
    await batch.commit();
  }

  Stream<List<AttendanceRecord>> watchSessionAttendance(String sessionId) {
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('sessionId', isEqualTo: sessionId)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(AttendanceRecord.fromFirestore).toList());
  }

  Stream<List<AttendanceRecord>> watchAllAttendance() {
    return _db.collection(AppConstants.attendanceCollection).snapshots().noticeErrors().map(
      (snap) {
        final records = snap.docs.map(AttendanceRecord.fromFirestore).toList();
        records.sort((a, b) {
          final aAt = a.joinedAt;
          final bAt = b.joinedAt;
          if (aAt != null && bAt != null) return bAt.compareTo(aAt);
          if (aAt != null) return -1;
          if (bAt != null) return 1;
          return b.sessionDate.compareTo(a.sessionDate);
        });
        return records;
      },
    );
  }

  /// Attendance from [day] (yyyy-MM-dd) onwards, read once. The Reports tab
  /// uses this instead of watching the whole collection.
  Future<List<AttendanceRecord>> attendanceSince(String day) async {
    final snap = await _db
        .collection(AppConstants.attendanceCollection)
        .where('sessionDate', isGreaterThanOrEqualTo: day)
        .get();
    return snap.docs.map(AttendanceRecord.fromFirestore).toList();
  }

  /// Class sessions from [day] (yyyy-MM-dd) onwards, newest first, read once.
  Future<List<ClassSession>> classSessionsSince(String day) async {
    final snap = await _db
        .collection(AppConstants.classSessionsCollection)
        .where('sessionDate', isGreaterThanOrEqualTo: day)
        .get();
    final sessions = snap.docs.map(ClassSession.fromFirestore).toList();
    sessions.sort((a, b) {
      final byDate = b.sessionDate.compareTo(a.sessionDate);
      if (byDate != 0) return byDate;
      return a.startMinutes.compareTo(b.startMinutes);
    });
    return sessions;
  }

  Future<int> getSessionJoinedCount(String sessionId) async {
    final snap = await _db
        .collection(AppConstants.attendanceCollection)
        .where('sessionId', isEqualTo: sessionId)
        .get();
    return snap.docs
        .where((doc) => doc.data()['attended'] as bool? ?? false)
        .length;
  }

  bool isSessionFull(ClassSession session, int joinedCount) {
    return joinedCount >= session.capacity;
  }

  Stream<List<AttendanceRecord>> watchStudentAttendance(String studentId) {
    return watchStudentJoinedSessions(studentId);
  }

  /// Joined / attended records for a student (direct query — no full session scan).
  Stream<List<AttendanceRecord>> watchStudentJoinedSessions(String studentId) {
    if (studentId.isEmpty) {
      return Stream.value(const []);
    }

    return _db
        .collection(AppConstants.attendanceCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map((snap) {
      final records = snap.docs
          .map(AttendanceRecord.fromFirestore)
          .where((r) => r.attended || r.joinedByStudent)
          .toList();
      records.sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
      return records;
    });
  }

  /// Owner 2026-12-15 (no fixed teacher per student): the classes one student
  /// is booked in or came to (not the ones taken off), from their attendance
  /// records.
  Stream<List<ClassSession>> watchStudentBookedSessions(String studentId) {
    if (studentId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .noticeErrors()
        .asyncMap((snap) async {
      final ids = <String>{
        for (final d in snap.docs)
          if (AttendanceRecord.fromFirestore(d).inClass)
            (d.data()['sessionId'] as String?) ?? '',
      }..remove('');
      final list = ids.toList();
      final out = <ClassSession>[];
      for (var i = 0; i < list.length; i += 30) {
        final chunk = list.sublist(i, i + 30 > list.length ? list.length : i + 30);
        final s = await _db
            .collection(AppConstants.classSessionsCollection)
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        out.addAll(s.docs.map(ClassSession.fromFirestore));
      }
      out.sort((a, b) {
        final d = b.sessionDate.compareTo(a.sessionDate);
        return d != 0 ? d : a.startMinutes.compareTo(b.startMinutes);
      });
      return out;
    });
  }

  int totalRemainingClassSessions(List<StudentClassTerm> terms) {
    return terms
        .where((t) => t.isActive && t.isWithinTermDates)
        .fold<int>(0, (total, t) => total + t.sessionsRemaining);
  }

  Stream<List<AttendanceRecord>> watchCreditedClassHistory(String studentId) {
    return _db
        .collection(AppConstants.attendanceCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map((snap) {
      final records = snap.docs
          .map(AttendanceRecord.fromFirestore)
          .where((r) => r.sessionCredited)
          .toList();
      records.sort((a, b) {
        final byDate = b.sessionDate.compareTo(a.sessionDate);
        if (byDate != 0) return byDate;
        return b.startMinutes.compareTo(a.startMinutes);
      });
      return records;
    });
  }

  /// Concludes a class through the `closeSession` function (Build 7): one
  /// transaction that charges the vouchers, writes the voucher ledger and
  /// closes the session; a second call changes nothing. [statuses] maps
  /// studentId → `hadir` | `izin` | `alpa`; hadir uses a session; who
  /// did not come is taken off the class (alpa uses one only with the thesis
  /// rule `absentUsesSession`).
  Future<ConcludeClassResult> concludeClassSession(
    String sessionId, {
    Map<String, String> statuses = const {},
  }) async {
    try {
      final r = await TeachingDayService().close(sessionId, statuses);
      return ConcludeClassResult(
        creditedCount: r.credited,
        failedStudents: r.failed,
        excusedCount: r.excused,
      );
    } on TeachingDayException catch (e) {
      throw ClassConcludeException(e.message);
    }
  }

  Future<void> _assertCanJoinClass(String studentId) async {
    final snap = await _db
        .collection(AppConstants.studentClassTermsCollection)
        .where('studentId', isEqualTo: studentId)
        .where('status', isEqualTo: StudentClassTerm.statusActive)
        .get();

    final terms = snap.docs.map(StudentClassTerm.fromFirestore).toList();
    final usable = terms
        .where((t) => t.sessionsRemaining > 0 && t.isWithinTermDates)
        .toList();

    if (usable.isEmpty) {
      final hasCreditsOutsideDates = terms.any((t) => t.sessionsRemaining > 0);
      throw NoClassCreditsException(
        reason: hasCreditsOutsideDates
            ? 'Your term is outside its start/deadline dates. Ask your teacher to update the dates.'
            : null,
      );
    }
  }

  Future<void> _enrollInSession({
    required ClassSession session,
    required String studentId,
    required String studentName,
    required String joinedBy,
    String? studentNameChinese,
  }) async {
    if (session.isConcluded) {
      throw const ClassConcludeException('This class has already concluded.');
    }

    final docId = '${session.id}_$studentId';
    final docRef = _db.collection(AppConstants.attendanceCollection).doc(docId);
    final existing = await docRef.get();
    if (existing.exists) {
      if (AttendanceRecord.fromFirestore(existing).inClass) return;
    }

    await _assertCanJoinClass(studentId);

    final joinedCount = await getSessionJoinedCount(session.id);
    if (joinedCount >= session.capacity) {
      throw SessionFullException(capacity: session.capacity);
    }

    final record = AttendanceRecord(
      id: docId,
      sessionId: session.id,
      studentId: studentId,
      teacherId: session.teacherId,
      sessionDate: session.sessionDate,
      sessionTitle: session.sessionTitle,
      startMinutes: session.startMinutes,
      endMinutes: session.endMinutes,
      attended: true,
      joinedBy: joinedBy,
      studentName: studentName.trim(),
      studentNameChinese: studentNameChinese?.trim(),
      sessionCredited: false,
    );

    // Owner 2026-12-15: a name taken off by mistake can be added again. The old
    // cancelled record (no booking, nothing charged) is removed first, since
    // the rules let staff only create a walk-in, not rewrite a record.
    if (existing.exists) await docRef.delete();
    await docRef.set(record.toMap());
  }

  /// Owner 2026-12-15: the admin sets the seats of one class, also a timetable class
  /// and one that has started, until it is closed. `capacityOverride` keeps
  /// the daily timetable job from putting the schedule's number back.
  Future<void> setSessionCapacity(String sessionId, int capacity) => _db
      .collection(AppConstants.classSessionsCollection)
      .doc(sessionId)
      .update({
        'capacity': capacity,
        'capacityOverride': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Staff take a name off a class. A booking holds a voucher session, so the
  /// `cancelBooking` function gives it back (owner 2026-12-14: also after the
  /// class started, until it is closed); a walk-in's record is deleted here.
  Future<void> removeStudentFromSession({
    required String sessionId,
    required String studentId,
    bool booked = false,
  }) async {
    if (booked) {
      await FirebaseFunctions.instance
          .httpsCallable('cancelBooking')
          .call({'sessionId': sessionId, 'studentId': studentId});
      return;
    }
    await leaveSession(sessionId: sessionId, studentId: studentId);
  }

  Future<void> addStudentToSession({
    required ClassSession session,
    required String studentId,
    required String studentName,
    String? studentNameChinese,
  }) async {
    await _enrollInSession(
      session: session,
      studentId: studentId,
      studentName: studentName,
      studentNameChinese: studentNameChinese,
      joinedBy: 'teacher',
    );
  }

  Future<void> leaveSession({
    required String sessionId,
    required String studentId,
  }) async {
    final session = await getClassSession(sessionId);
    if (session?.isConcluded == true) {
      throw const ClassConcludeException(
        'This class is concluded — you cannot leave it.',
      );
    }

    final docId = '${sessionId}_$studentId';
    final docRef = _db.collection(AppConstants.attendanceCollection).doc(docId);
    final existing = await docRef.get();
    if (existing.exists) {
      final record = AttendanceRecord.fromFirestore(existing);
      if (record.sessionCredited &&
          record.classTermId != null &&
          record.classTermId!.isNotEmpty) {
        await _refundClassSession(record.classTermId!);
      }
    }
    await docRef.delete();
  }

  Future<void> joinSession({
    required ClassSession session,
    required String studentId,
    required String studentName,
    String? studentNameChinese,
  }) async {
    if (session.isConcluded) {
      throw const ClassConcludeException('This class has already concluded.');
    }
    if (!session.isOpen) {
      throw StateError('This session is closed.');
    }

    final docRef = _db
        .collection(AppConstants.attendanceCollection)
        .doc('${session.id}_$studentId');
    final existing = await docRef.get();
    if (existing.exists) return;

    await _enrollInSession(
      session: session,
      studentId: studentId,
      studentName: studentName,
      studentNameChinese: studentNameChinese,
      joinedBy: 'student',
    );
  }

  Future<void> setAttendanceStatus({
    required String sessionId,
    required String studentId,
    required String status,
  }) async {
    await _db
        .collection(AppConstants.attendanceCollection)
        .doc('${sessionId}_$studentId')
        .update({'attendanceStatus': status});
  }
}
