import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/paging/date_range.dart';
import '../core/paging/paged_controller.dart';
import '../core/session/active_firebase.dart';
import '../models/app_user.dart';
import '../models/marking_item.dart';
import '../core/utils/load_errors.dart';

/// The marking queue (Build 2A): answers the scoring functions could not
/// settle alone. Reads follow the rules (a teacher: their own queue; an
/// admin: all); marks go through the `markAnswer` function, which re-scores
/// the result and tells the student when it is final.
class MarkingService {
  MarkingService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _db = firestore ?? ActiveFirebase.firestore,
        _functions = functions ?? ActiveFirebase.functions;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// Build 9A session 2: the open queue, newest first, within [range].
  /// Owner 2026-12-15 (no fixed teacher per student): any teacher marks any
  /// open answer, so the queue is shared.
  Query<Map<String, dynamic>> openQuery(AppUser user,
      [DateRangeSel range = const DateRangeSel.all()]) {
    final Query<Map<String, dynamic>> q = _db.collection('marking_items');
    return applyDateRange(
        q
            .where('status', isEqualTo: 'open')
            .orderBy('createdAt', descending: true),
        'createdAt',
        range);
  }

  PageSource<MarkingItem> openSource(AppUser user, DateRangeSel range) =>
      FirestorePageSource(openQuery(user, range), MarkingItem.fromDoc);

  /// How many answers wait for [user] (a count, no documents read).
  Future<int> openCount(AppUser user) async =>
      (await openQuery(user).count().get()).count ?? 0;

  /// Open answers waiting for [user], newest first.
  Stream<List<MarkingItem>> watchOpen(AppUser user) {
    final Query<Map<String, dynamic>> q = _db.collection('marking_items');
    return q
        .where('status', isEqualTo: 'open')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots().noticeErrors()
        .map((s) => s.docs.map(MarkingItem.fromDoc).toList());
  }

  /// Longest comment and corrected text the function keeps.
  static const maxComment = 1000;
  static const maxCorrection = 4000;

  /// Typed answer: `keep` (the machine's half), `full` or `zero`. The
  /// student reads [comment] and [correction] with the mark.
  Future<double> markTyped(
    String itemId,
    String decision, {
    String comment = '',
    String correction = '',
  }) =>
      _mark({'itemId': itemId, 'decision': decision}, comment, correction);

  /// Free writing with the rubric (grammar 0-40, vocabulary 0-30,
  /// content 0-30). Returns the points given.
  Future<double> markRubric(
    String itemId, {
    required int grammar,
    required int vocabulary,
    required int content,
    String comment = '',
    String correction = '',
  }) =>
      _mark({
        'itemId': itemId,
        'rubric': {
          'grammar': grammar,
          'vocabulary': vocabulary,
          'content': content,
        },
      }, comment, correction);

  Future<double> _mark(
      Map<String, Object?> data, String comment, String correction) async {
    final r = await _functions.httpsCallable('markAnswer').call({
      ...data,
      if (comment.trim().isNotEmpty) 'comment': comment.trim(),
      if (correction.trim().isNotEmpty) 'correction': correction.trim(),
    });
    return ((r.data as Map)['points'] as num?)?.toDouble() ?? 0;
  }
}
