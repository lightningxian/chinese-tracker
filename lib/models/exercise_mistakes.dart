import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/paging/date_range.dart';

/// One question on a student's mistakes list.
class MistakeItem {
  const MistakeItem({
    required this.questionId,
    required this.exerciseId,
    required this.dueDay,
    this.addedAt,
    this.right = 0,
    this.lastRightDay = '',
  });

  final String questionId;
  final String exerciseId;

  /// Jakarta day `yyyyMMdd` it comes back for practice.
  final String dueDay;
  final DateTime? addedAt;

  /// Times right in a row since it was wrong (0 or 1; the second time takes
  /// it off the list).
  final int right;
  final String lastRightDay;
}

/// A student's mistakes list (`exercise_mistakes/{uid}`, written by
/// functions only): questions answered wrong that come back until they were
/// right twice.
class ExerciseMistakes {
  const ExerciseMistakes([this.items = const [], this.lastPlayedAt]);

  final List<MistakeItem> items;

  /// When the last practice round was finished; null before the first one.
  final DateTime? lastPlayedAt;

  int get total => items.length;

  /// Items to practise on [today] (`yyyyMMdd`, see [dayKey]).
  int dueCount(String today) =>
      items.where((i) => i.dueDay.compareTo(today) <= 0).length;

  /// The day the next ones come back when none is due on [today]; null when
  /// some are due now or the list is empty.
  DateTime? nextDue(String today) {
    if (items.isEmpty || dueCount(today) > 0) return null;
    final first = items
        .map((i) => i.dueDay)
        .reduce((a, b) => a.compareTo(b) <= 0 ? a : b);
    return DateTime.tryParse(first);
  }

  /// `yyyyMMdd` of [day], by default today in Jakarta.
  static String dayKey([DateTime? day]) =>
      DateRangeSel.isoDay(day ?? DateRangeSel.jakartaToday())
          .replaceAll('-', '');

  factory ExerciseMistakes.fromFirestore(
          DocumentSnapshot<Map<String, dynamic>> doc) =>
      ExerciseMistakes.fromMap(doc.data());

  /// A missing document is an empty list.
  factory ExerciseMistakes.fromMap(Map<String, dynamic>? data) {
    final raw = data?['items'];
    return ExerciseMistakes([
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value case final Map v)
            MistakeItem(
              questionId: '${e.key}',
              exerciseId: v['exerciseId'] as String? ?? '',
              dueDay: v['dueDay'] as String? ?? '',
              addedAt: v['addedAtMs'] is num
                  ? DateTime.fromMillisecondsSinceEpoch(
                      (v['addedAtMs'] as num).toInt())
                  : null,
              right: (v['right'] as num?)?.toInt() ?? 0,
              lastRightDay: v['lastRightDay'] as String? ?? '',
            ),
    ], (data?['lastPlayedAt'] as Timestamp?)?.toDate());
  }
}
