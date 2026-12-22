import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/session/active_firebase.dart';

/// Owner 2026-12-01: when the app hits an error on someone's device, a short
/// record goes to `client_errors` (admins read it under Centre settings →
/// App errors). Signed-in users only; at most [_maxPerVisit] per visit and
/// never the same error twice, so a broken screen cannot flood the list.
/// Reporting never throws.
/// In a preview (owner 2026-12-22) the admin's own sign-in writes it: the
/// preview account may write nothing. What a preview may not do is no error.
abstract final class ErrorReporter {
  static const collection = 'client_errors';
  static const _maxPerVisit = 20;
  static final _seen = <String>{};
  static int _sent = 0;

  static Future<void> report(Object error, StackTrace? stack, {String where = ''}) async {
    try {
      if (Firebase.apps.isEmpty) return;
      final place = previewWhere(error, where);
      if (place == null) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final message = _cut(error.toString(), 500);
      final key = '${error.runtimeType}:${_cut(message, 160)}';
      if (_sent >= _maxPerVisit || !_seen.add(key)) return;
      _sent++;
      await FirebaseFirestore.instance.collection(collection).add({
        'uid': user.uid,
        'email': user.email ?? '',
        'message': message,
        'type': _cut(error.runtimeType.toString(), 80),
        'stack': _cut(stack?.toString() ?? '', 2000),
        'where': _cut(place, 300),
        'page': _cut(Uri.base.path, 200),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Never let reporting itself break the app.
    }
  }

  /// [where] as it is recorded, 'preview ...' inside a preview; null = not
  /// recorded.
  @visibleForTesting
  static String? previewWhere(Object error, String where) {
    if (!ActiveFirebase.isPreview) return where;
    return refusedInPreview(error) ? null : 'preview $where'.trim();
  }

  static String _cut(String s, int max) => s.length <= max ? s : s.substring(0, max);
}
