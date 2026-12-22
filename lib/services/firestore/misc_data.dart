part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. Notifications, settings and everything else.
/// Same library as the service, so call sites are unchanged.
extension FirestoreServiceMiscData on FirestoreService {

  /// Admins manage every exercise. An active teacher manages only packages
  /// (bank-based, no questions inside) whose `teacherId` is their own uid:
  /// [newTeacherId] for a create or save, and every doc in [exerciseIds]
  /// that already exists. Mirrors the `exercises` rules.
  Future<void> _ensureCanManagePackages({
    Iterable<String> exerciseIds = const [],
    String? newTeacherId,
  }) async {
    // Owner 2026-12-22: said as the rules would say it, before the role of
    // the preview account gives a wrong reason.
    if (_preview) {
      throw FirebaseException(
          plugin: 'cloud_firestore', code: 'permission-denied');
    }
    ExerciseAuthoringPlatform.ensureWeb();
    final me = await _currentUserRole();
    if (me == null ||
        (me.role != AppConstants.roleAdmin &&
            me.role != AppConstants.roleTeacher)) {
      throw ExerciseAuthoringPlatformException(
        ExerciseAuthoringPlatform.staffOnlyMessage,
      );
    }
    if (me.role == AppConstants.roleAdmin) return;
    if (newTeacherId != null && newTeacherId != me.uid) {
      throw ExerciseAuthoringPlatformException(
        ExerciseAuthoringPlatform.ownPackagesOnlyMessage,
      );
    }
    final ids = exerciseIds.toSet();
    if (ids.isEmpty) return;
    final col = _db.collection(AppConstants.exercisesCollection);
    final snaps = await Future.wait([for (final id in ids) col.doc(id).get()]);
    for (final snap in snaps) {
      final data = snap.data();
      final questions = data?['questions'] as List? ?? const [];
      if (data == null || data['teacherId'] != me.uid || questions.isNotEmpty) {
        throw ExerciseAuthoringPlatformException(
          ExerciseAuthoringPlatform.ownPackagesOnlyMessage,
        );
      }
    }
  }

  Future<int> countOf(Query<Map<String, dynamic>> query) async =>
      (await query.count().get()).count ?? 0;

  /// Students waiting for approval (the Approval chip's badge).
  Future<int> pendingRegistrations() => countOf(_db
      .collection(AppConstants.usersCollection)
      .where('role', isEqualTo: AppConstants.roleStudent)
      .where('status', isEqualTo: AppUser.statusPending));

  Future<void> createNotification(AppNotification notification) async {
    await _db.collection(AppConstants.notificationsCollection).add(
          notification.toMap(),
        );
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _db
        .collection(AppConstants.notificationsCollection)
        .doc(notificationId)
        .update({'read': true});
  }

  Stream<OrgSettings> watchOrgSettings() {
    return _orgSettingsRef.snapshots().noticeErrors().map(
          (doc) =>
              doc.exists ? OrgSettings.fromSnapshot(doc) : OrgSettings.defaults,
        );
  }

  Future<OrgSettings> getOrgSettings() async {
    final doc = await _orgSettingsRef.get();
    return doc.exists ? OrgSettings.fromSnapshot(doc) : OrgSettings.defaults;
  }

  Future<void> updateOrgSettings(OrgSettings settings) async {
    await _orgSettingsRef.set({
      ...settings.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': _auth.currentUser?.uid,
    }, SetOptions(merge: true));
  }

  // ---------------------------------------------------------------------------
  // Audit log (Tier 3 · Phase 2) — read-only for admins; writes via Functions.
  // ---------------------------------------------------------------------------

  /// Build 9A: the audit log, one page at a time, newest first, within
  /// [range] and (optionally) one action group. Index: action + createdAt.
  PageSource<AuditLog> auditLogSource(DateRangeSel range,
      {AuditActionGroup? group}) {
    Query<Map<String, dynamic>> q =
        _db.collection(AppConstants.auditLogsCollection);
    if (group != null) q = q.where('action', whereIn: group.actions);
    q = applyDateRange(
        q.orderBy('createdAt', descending: true), 'createdAt', range);
    return FirestorePageSource(q, AuditLog.fromFirestore);
  }
}
