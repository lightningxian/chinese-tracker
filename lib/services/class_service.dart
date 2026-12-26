import 'package:cloud_functions/cloud_functions.dart';
import 'package:intl/intl.dart';

import '../core/session/active_firebase.dart';
import '../core/utils/load_errors.dart' show serverMessage;

/// One reason why a class cannot be at that time: the teacher or the room is
/// taken, the teacher has a day off... The server writes both languages.
class ConflictReason {
  const ConflictReason({this.code = '', required this.text, this.textId = ''});

  final String code;
  final String text;
  final String textId;

  String words({required bool indonesian}) =>
      indonesian && textId.isNotEmpty ? textId : text;

  /// Reads `[{code, text, textId}]`; a plain string counts as its own text.
  static List<ConflictReason> listOf(Object? raw) => [
        for (final x in (raw is List ? raw : const []))
          if (x is Map)
            ConflictReason(
              code: '${x['code'] ?? ''}',
              text: '${x['text'] ?? ''}',
              textId: '${x['textId'] ?? ''}',
            )
          else if (x is String)
            ConflictReason(text: x),
      ];
}

/// The server's reasons or warnings in the app's language, for services that
/// hand on plain text.
List<String> conflictTexts(Object? raw) => [
      for (final r in ConflictReason.listOf(raw))
        r.words(indonesian: (Intl.defaultLocale ?? '').startsWith('id')),
    ];

/// What a refused call says: its reasons in the app's language, or the
/// server's own sentence when it gave none.
String refusalText(FirebaseFunctionsException e) {
  final d = e.details;
  final reasons = conflictTexts(d is Map ? d['reasons'] : null);
  return reasons.isEmpty ? serverMessage(e, e.code) : reasons.join(' ');
}

/// The class was not saved or moved: it clashes with something.
class ClassConflictException implements Exception {
  const ClassConflictException(this.reasons);
  final List<ConflictReason> reasons;

  @override
  String toString() => reasons.map((r) => r.text).join(' ');
}

/// A booked student who cannot come along to the new time.
class CannotMove {
  const CannotMove({required this.id, required this.name, required this.reason});

  final String id;
  final String name;

  /// `overlap` (another booking then) or `expired` (the voucher ends before).
  final String reason;
}

/// A helper teacher who cannot come along: why, in both languages.
class HelperCannot {
  const HelperCannot({required this.name, required this.why});

  final String name;
  final ConflictReason why;
}

/// The answer of `moveSession`. With [needsConfirm] nothing was changed yet.
class MoveResult {
  const MoveResult({
    this.needsConfirm = false,
    this.students = const [],
    this.helpers = const [],
    this.moved = 0,
    this.removed = 0,
  });

  final bool needsConfirm;
  final List<CannotMove> students;
  final List<HelperCannot> helpers;
  final int moved;
  final int removed;

  factory MoveResult.fromMap(Map<String, dynamic> m) {
    // A count, or the list of those students.
    int n(Object? v) => v is num ? v.toInt() : (v is List ? v.length : 0);
    return MoveResult(
      needsConfirm: m['needsConfirm'] == true,
      students: [
        for (final s in (m['students'] is List ? m['students'] as List : const []))
          if (s is Map)
            CannotMove(
              id: '${s['id'] ?? ''}',
              name: '${s['name'] ?? ''}',
              reason: '${s['reason'] ?? ''}',
            ),
      ],
      helpers: [
        for (final h in (m['helpers'] is List ? m['helpers'] as List : const []))
          if (h is Map)
            HelperCannot(
              name: '${h['name'] ?? ''}',
              why: ConflictReason(
                  text: '${h['text'] ?? ''}', textId: '${h['textId'] ?? ''}'),
            ),
      ],
      moved: n(m['moved']),
      removed: n(m['removed']),
    );
  }
}

/// Saves and moves one class. The editors' view models use this, so their
/// tests can give a fake.
abstract interface class ClassEditData {
  /// Creates a one-off class, or edits one when [input] has a `sessionId`.
  /// Returns the server's warnings. Throws [ClassConflictException].
  Future<List<ConflictReason>> saveClass(Map<String, dynamic> input);

  /// Moves one class that has not started. Throws [ClassConflictException].
  Future<MoveResult> moveSession(Map<String, dynamic> input);
}

/// 2026-12-25: one-off classes and moved classes are written by the
/// `saveClass` and `moveSession` functions, which check for a clash and take
/// the bookings along; the app writes neither itself.
class ClassService implements ClassEditData {
  ClassService({FirebaseFunctions? functions})
      : _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> _call(
      String name, Map<String, dynamic> input) async {
    try {
      final r = await _functions.httpsCallable(name).call<Object?>(input);
      final d = r.data;
      return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    } on FirebaseFunctionsException catch (e) {
      final d = e.details;
      if (d is Map && d['reason'] == 'conflict') {
        throw ClassConflictException(ConflictReason.listOf(d['reasons']));
      }
      rethrow;
    }
  }

  @override
  Future<List<ConflictReason>> saveClass(Map<String, dynamic> input) async =>
      ConflictReason.listOf((await _call('saveClass', input))['warnings']);

  @override
  Future<MoveResult> moveSession(Map<String, dynamic> input) async =>
      MoveResult.fromMap(await _call('moveSession', input));
}
