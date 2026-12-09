part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. Users, students, teachers and parents.
/// Same library as the service, so call sites are unchanged.
extension FirestoreServiceUsersData on FirestoreService {

  Future<AppUser?> getUser(String uid) async {
    final doc =
        await _db.collection(AppConstants.usersCollection).doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromFirestore(doc);
  }

  /// Uid and role of the signed-in user from their profile; null when
  /// signed out, without a profile or deactivated.
  Future<({String uid, String role})?> _currentUserRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    final doc =
        await _db.collection(AppConstants.usersCollection).doc(uid).get();
    final data = doc.data();
    if (data == null || data['active'] == false) return null;
    return (uid: uid, role: data['role'] as String? ?? '');
  }

  Future<bool> _currentUserIsAdmin() async =>
      (await _currentUserRole())?.role == AppConstants.roleAdmin;

  Stream<List<AppUser>> watchAllStudents() {
    return _usersByRole(AppConstants.roleStudent, activeOnly: true);
  }

  /// All platform users — merges per-role queries so admin sees the same
  /// student base as the teacher view (unfiltered collection reads are
  /// blocked by Firestore rules for non-matching documents).
  /// Build 9A session 2: the admin's Users list, a page at a time, by name.
  /// `listed`, `nameLower` and `searchPrefixes` are written by the
  /// `onUserSearchIndex` function (functions/user_search.js).
  Query<Map<String, dynamic>> userListQuery({
    String? role,
    bool? active,
    String search = '',
    String? level,
  }) {
    Query<Map<String, dynamic>> q = _db
        .collection(AppConstants.usersCollection)
        .where('listed', isEqualTo: true);
    if (role != null) q = q.where('role', isEqualTo: role);
    if (active != null) q = q.where('active', isEqualTo: active);
    // Build 9 part 2: the teacher's Students tab filters on the HSK level.
    if (level != null) q = q.where('level', isEqualTo: level);
    final term = UserSearch.normalize(search);
    if (term.isNotEmpty) q = q.where('searchPrefixes', arrayContains: term);
    return q.orderBy('nameLower');
  }

  PageSource<AppUser> userSource(Query<Map<String, dynamic>> query) =>
      FirestorePageSource(query, AppUser.fromFirestore);

  /// Accounts the search index does not cover yet (before an admin presses
  /// Rebuild user search once): all accounts minus the indexed ones.
  Future<int> usersNotIndexed() async {
    final col = _db.collection(AppConstants.usersCollection);
    final all = await countOf(col);
    final indexed = await countOf(col.where('listed', whereIn: [true, false]));
    return all - indexed;
  }

  /// Admin: writes the search index on every account (once after Build 9).
  Future<int> rebuildUserSearch() async {
    final r = await FirebaseFunctions.instance
        .httpsCallable('rebuildUserSearch',
            options: HttpsCallableOptions(timeout: const Duration(minutes: 9)))
        .call({});
    return ((r.data as Map)['written'] as num?)?.toInt() ?? 0;
  }

  Stream<List<AppUser>> watchAllUsers() {
    return _mergeUserRoleStreams([
      AppConstants.roleStudent,
      AppConstants.roleTeacher,
      AppConstants.roleAdmin,
      AppConstants.roleParent,
    ]);
  }

  Stream<List<AppUser>> _usersByRole(
    String role, {
    bool activeOnly = false,
  }) {
    return _db
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: role)
        .snapshots().noticeErrors()
        .map((snap) {
      var users = snap.docs.map(AppUser.fromFirestore).toList();
      if (activeOnly) {
        users = users.where((u) => u.active).toList();
      }
      users.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return users;
    });
  }

  Stream<List<AppUser>> _mergeUserRoleStreams(List<String> roles) {
    final streams = roles.map(_usersByRole).toList();
    return Stream.multi((controller) {
      final latest = List<List<AppUser>?>.filled(streams.length, null);
      final subs = <StreamSubscription<List<AppUser>>>[];

      void publish() {
        if (latest.any((list) => list == null)) return;
        final byId = <String, AppUser>{};
        for (final list in latest) {
          for (final user in list!) {
            byId[user.uid] = user;
          }
        }
        final merged = byId.values.toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        controller.add(merged);
      }

      for (var i = 0; i < streams.length; i++) {
        final index = i;
        subs.add(
          streams[i].listen(
            (users) {
              latest[index] = users;
              publish();
            },
            onError: controller.addError,
          ),
        );
      }

      controller.onCancel = () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      };
    });
  }

  Stream<List<AppUser>> watchAllTeachers() {
    return _usersByRole(AppConstants.roleTeacher);
  }

  Future<void> setUserActive({
    required String userId,
    required bool active,
  }) async {
    await _db.collection(AppConstants.usersCollection).doc(userId).update({
      'active': active,
    });
  }

  /// Same field for several users at once (Users tab bulk action).
  Future<void> setUsersActive(Iterable<String> userIds, bool active) =>
      _updateUsers(userIds, {'active': active});

  Future<void> _updateUsers(
    Iterable<String> userIds,
    Map<String, dynamic> data,
  ) async {
    final ids = userIds.toSet().toList();
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(chunkSize)) {
        batch.update(
            _db.collection(AppConstants.usersCollection).doc(id), data);
      }
      await batch.commit();
    }
  }

  Future<void> updateUserProfile({
    required String userId,
    String? name,
    String? nameIndonesian,
    String? nameChinese,
    String? whatsapp,
    String? photoUrl,
    String? parentName,
    String? parentPhone,
    String? level,
    int? termSize,
    String? phone,
    List<String>? levels,
  }) async {
    final updates = <String, dynamic>{};
    // Build 3: a teacher's levels (admin only in the rules).
    if (levels != null) updates['levels'] = levels;
    if (name != null) updates['name'] = name.trim();
    if (nameIndonesian != null) {
      final trimmed = nameIndonesian.trim();
      updates['nameIndonesian'] =
          trimmed.isEmpty ? FieldValue.delete() : trimmed;
      if (trimmed.isNotEmpty && name == null) {
        updates['name'] = trimmed;
      }
    }
    if (nameChinese != null) {
      final trimmed = nameChinese.trim();
      updates['nameChinese'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (whatsapp != null) {
      final trimmed = whatsapp.trim();
      updates['whatsapp'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (photoUrl != null) {
      final trimmed = photoUrl.trim();
      updates['photoUrl'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (parentName != null) {
      final trimmed = parentName.trim();
      updates['parentName'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (parentPhone != null) {
      final trimmed = parentPhone.trim();
      updates['parentPhone'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (level != null) {
      updates['level'] = LevelUtils.normalizeHskLevel(level) ?? level;
    }
    if (termSize != null) updates['termSize'] = termSize;
    if (phone != null) {
      final trimmed = phone.trim();
      updates['phone'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
    }
    if (updates.isEmpty) return;
    await _db
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update(updates);
  }

  /// Build 9A session 2: a student's classes, newest first, within [range]
  /// (index studentId + sessionDate desc).
  PageSource<AttendanceRecord> studentVisitSource(
          String studentId, DateRangeSel range) =>
      FirestorePageSource(
        applyDateRange(
          _db
              .collection(AppConstants.attendanceCollection)
              .where('studentId', isEqualTo: studentId)
              .orderBy('sessionDate', descending: true),
          'sessionDate',
          range,
          kind: DateFieldKind.isoDay,
        ),
        AttendanceRecord.fromFirestore,
      );

  /// Notifications addressed to this user plus broadcasts for their role.
  ///
  /// Firestore rules cannot filter a broad query, so this asks only for what
  /// the rules allow: `userId == uid`, and `userId == '' && forRole in (...)`.
  /// Broadcasts are stored with `userId: ''` (see AppNotification.toMap and
  /// functions/index.js); older broadcasts without the field are not shown.
  Stream<List<AppNotification>> watchNotificationsForUser(AppUser user) {
    final col = _db.collection(AppConstants.notificationsCollection);
    final audiences = <String>[
      if (user.isAdmin) AppConstants.roleAdmin,
      if (user.isTeacher) AppConstants.roleTeacher,
      if (user.isStudent) AppConstants.roleStudent,
      'all',
    ];
    // Build 9 Then list: the bell reads only the newest notices (the sheet
    // shows 12; the unread badge counts within these), not every notice
    // ever sent. Indexes userId + createdAt, userId + forRole + createdAt.
    const newest = 30;
    final mine = col
        .where('userId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .limit(newest)
        .snapshots().noticeErrors();
    final broadcast = col
        .where('userId', isEqualTo: '')
        .where('forRole', whereIn: audiences)
        .orderBy('createdAt', descending: true)
        .limit(newest)
        .snapshots().noticeErrors();

    final controller = StreamController<List<AppNotification>>();
    var ownItems = const <AppNotification>[];
    var broadcastItems = const <AppNotification>[];
    var gotOwn = false;
    var gotBroadcast = false;
    StreamSubscription? ownSub;
    StreamSubscription? broadcastSub;

    void emit() {
      if (!gotOwn || !gotBroadcast) return;
      final items = [...ownItems, ...broadcastItems];
      items.sort((a, b) {
        final aAt = a.createdAt;
        final bAt = b.createdAt;
        if (aAt == null && bAt == null) return 0;
        if (aAt == null) return 1;
        if (bAt == null) return -1;
        return bAt.compareTo(aAt);
      });
      controller.add(items);
    }

    controller.onListen = () {
      ownSub = mine.listen((snap) {
        ownItems = snap.docs.map(AppNotification.fromFirestore).toList();
        gotOwn = true;
        emit();
      }, onError: controller.addError);
      broadcastSub = broadcast.listen((snap) {
        broadcastItems = snap.docs.map(AppNotification.fromFirestore).toList();
        gotBroadcast = true;
        emit();
      }, onError: controller.addError);
    };
    controller.onCancel = () async {
      await ownSub?.cancel();
      await broadcastSub?.cancel();
    };
    return controller.stream;
  }

  // ---------------------------------------------------------------------------
  // Parent access (Phase 2)
  // ---------------------------------------------------------------------------

  Stream<List<AppUser>> watchAllParents() {
    return _usersByRole(AppConstants.roleParent);
  }

  /// Live list of the specific students linked to a parent. Firestore has no
  /// `documentId in [...]` stream helper, so we merge per-doc snapshots.
  Stream<List<AppUser>> watchUsersByIds(Iterable<String> ids) {
    final list = ids.where((id) => id.isNotEmpty).toSet().toList()..sort();
    if (list.isEmpty) return Stream.value(const []);

    late StreamController<List<AppUser>> controller;
    final cache = <String, AppUser?>{for (final id in list) id: null};
    final subs = <StreamSubscription>[];

    void emit() {
      if (controller.isClosed) return;
      final users = cache.values.whereType<AppUser>().toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      controller.add(users);
    }

    controller = StreamController<List<AppUser>>(
      onListen: () {
        for (final id in list) {
          subs.add(
            _db
                .collection(AppConstants.usersCollection)
                .doc(id)
                .snapshots().noticeErrors()
                .listen(
              (doc) {
                cache[id] = doc.exists ? AppUser.fromFirestore(doc) : null;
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

  /// Sets the children a parent account can see, plus the derived set of
  /// teacher ids (so parents can read their children's class sessions). Admin
  /// -only in practice (rules gate the write).
  Future<void> setParentChildren({
    required String parentId,
    required List<String> studentIds,
    List<String>? teacherIds,
  }) async {
    final resolvedTeacherIds =
        teacherIds ?? await _teacherIdsForStudents(studentIds);
    await _db.collection(AppConstants.usersCollection).doc(parentId).update({
      'studentIds': studentIds,
      'teacherIds': resolvedTeacherIds,
    });
  }

  Future<List<String>> _teacherIdsForStudents(List<String> studentIds) async {
    final teacherIds = <String>{};
    for (final id in studentIds) {
      if (id.isEmpty) continue;
      final doc =
          await _db.collection(AppConstants.usersCollection).doc(id).get();
      final tid = doc.data()?['teacherId'] as String?;
      if (tid != null && tid.isNotEmpty) teacherIds.add(tid);
    }
    return teacherIds.toList();
  }

  /// Ensures the student has a stable [parentCode] that a parent can enter to
  /// link to this child, returning it. Safe to call repeatedly.
  Future<String> ensureParentCode(String studentId) async {
    final ref = _db.collection(AppConstants.usersCollection).doc(studentId);
    final snap = await ref.get();
    final existing = snap.data()?['parentCode'] as String?;
    if (existing != null && existing.isNotEmpty) return existing;

    final code = _generateParentCode();
    await ref.update({'parentCode': code});
    return code;
  }

  String _generateParentCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    return List.generate(6, (_) => alphabet[rand.nextInt(alphabet.length)])
        .join();
  }
}
