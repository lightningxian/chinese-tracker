import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../core/session/active_firebase.dart';
import '../core/session/preview_session.dart';

/// Preview (owner 2026-12-22): one of the admin's own preview accounts, as
/// the Preview page lists it. Its document is `users/{id}`.
@immutable
class PreviewAccount {
  const PreviewAccount({
    required this.id,
    required this.kind,
    required this.name,
    this.nameChinese = '',
    this.level = '',
    this.createdAt,
  });

  /// Null when the document is not a preview account.
  static PreviewAccount? fromMap(String id, Map<String, dynamic> data) {
    final kind = PreviewKind.fromRole(data['role']);
    if (kind == null) return null;
    return PreviewAccount(
      id: id,
      kind: kind,
      name: (data['name'] ?? '').toString(),
      nameChinese: (data['nameChinese'] ?? '').toString(),
      level:
          kind == PreviewKind.student ? (data['level'] ?? '').toString() : '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final PreviewKind kind;
  final String name;
  final String nameChinese;

  /// 'HSK 3'; empty for a teacher or a parent.
  final String level;
  final DateTime? createdAt;
}

/// The sign-in of an opened preview. The password works once for one
/// session and is never saved, logged or shown.
@immutable
class PreviewStart {
  const PreviewStart({
    required this.id,
    required this.email,
    required this.password,
    required this.session,
    required this.expiresAt,
    required this.kind,
    required this.viewUid,
  });

  final String id;
  final String email;
  final String password;
  final String session;
  final DateTime expiresAt;
  final PreviewKind kind;

  /// The real person looked at; empty for the admin's own sample account.
  final String viewUid;
}

/// The four preview functions and the admin's list of accounts. It sits
/// above the session tree and keeps the admin's own Firebase, so closing a
/// preview still runs as the admin.
class PreviewService {
  PreviewService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _db = firestore ?? ActiveFirebase.firestore,
        _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// At most this many per admin (functions/handlers/preview.js).
  static const maxAccounts = 6;

  /// The admin's own preview accounts, oldest first.
  Stream<List<PreviewAccount>> watchAccounts(String adminUid) => _db
      .collection('users')
      .where('previewOwner', isEqualTo: adminUid)
      .snapshots()
      .map((snap) => [
            for (final d in snap.docs)
              if (PreviewAccount.fromMap(d.id, d.data()) case final account?)
                account,
          ]..sort((a, b) {
              // A new account has no time yet: it goes last.
              final at = a.createdAt, bt = b.createdAt;
              if (at == null || bt == null) {
                return at == bt ? a.id.compareTo(b.id) : (at == null ? 1 : -1);
              }
              return at.compareTo(bt);
            }));

  /// Adds an account and returns its id. An empty [name] becomes "Admin
  /// Student", "Admin Teacher" or "Admin Parent" on the server.
  Future<String> createAccount({
    required PreviewKind kind,
    String name = '',
    String nameChinese = '',
    String level = '',
  }) async {
    final data = await _call('createPreviewAccount', {
      'kind': kind.name,
      if (name.trim().isNotEmpty) 'name': name.trim(),
      if (nameChinese.trim().isNotEmpty) 'nameChinese': nameChinese.trim(),
      if (kind == PreviewKind.student && level.isNotEmpty) 'level': level,
    });
    return data['id'].toString();
  }

  Future<void> removeAccount(String id) =>
      _call('removePreviewAccount', {'id': id});

  /// Only [PreviewSession.open] calls this and [stop]. [childLevels]: for a
  /// sample parent, the levels picked on the sample students' cards.
  Future<PreviewStart> start(
      {String? accountId,
      String? viewUid,
      String? level,
      Map<String, String> childLevels = const {}}) async {
    final data = await _call('startPreview', {
      if (accountId != null) 'id': accountId,
      if (viewUid != null) 'viewUid': viewUid,
      if (level != null && level.isNotEmpty) 'level': level,
      if (childLevels.isNotEmpty) 'childLevels': childLevels,
    });
    return PreviewStart(
      id: data['id'] as String,
      email: data['email'] as String,
      password: data['password'] as String,
      session: data['session'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
          (data['expiresAtMs'] as num).toInt()),
      kind: PreviewKind.values.byName(data['kind'] as String),
      viewUid: (data['viewUid'] ?? '').toString(),
    );
  }

  Future<void> stop({required String id, required String session}) =>
      _call('stopPreview', {'id': id, 'session': session});

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> args) async {
    final result = await _functions.httpsCallable(name).call<Object?>(args);
    return Map<String, dynamic>.from(result.data as Map);
  }
}
