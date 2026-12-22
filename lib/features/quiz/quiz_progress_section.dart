import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/session/active_firebase.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../services/quiz_service.dart';

/// One HSK path of a student's Quiz, as staff and parents see it
/// (owner 2026-12-17): levels passed, stars, exams, missed words.
@immutable
class QuizPathSummary {
  const QuizPathSummary({
    required this.hsk,
    required this.total,
    required this.best,
    this.missed = 0,
    this.examEvery = 10,
    this.passScore = quizPassScore,
  });

  final int hsk;
  final int total;
  final Map<int, int> best;
  final int missed;

  /// The rules the path was last played with (2026-12-21; older entries: 10 / 70).
  final int examEvery;
  final int passScore;

  int get passed => best.values.where((s) => s >= passScore).length;
  int get stars => best.values.fold(0, (total, s) => total + quizStars(s, pass: passScore));
  int get examsPassed => best.entries
      .where((e) => quizIsExam(e.key, total, every: examEvery) && e.value >= passScore)
      .length;
  int get examsTotal {
    if (total <= 0) return 0;
    var n = total ~/ examEvery;
    if (total % examEvery != 0) n++;
    return n;
  }

  /// The `quiz_progress/{uid}` document (functions write it) as one entry
  /// per HSK level that was played, lowest first.
  static List<QuizPathSummary> listFrom(Map<String, dynamic>? doc) {
    if (doc == null) return const [];
    final missed = doc['missed'] is Map ? Map<String, dynamic>.from(doc['missed'] as Map) : const <String, dynamic>{};
    final out = <QuizPathSummary>[];
    for (var hsk = 1; hsk <= 6; hsk++) {
      final raw = doc['hsk$hsk'];
      final m = missed['hsk$hsk'];
      final missedCount = m is List ? m.length : 0;
      if (raw is! Map && missedCount == 0) continue;
      final entry = raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{};
      final best = <int, int>{};
      if (entry['best'] is Map) {
        for (final e in (entry['best'] as Map).entries) {
          final n = int.tryParse('${e.key}');
          if (n != null && e.value is num) best[n] = (e.value as num).toInt();
        }
      }
      out.add(QuizPathSummary(
        hsk: hsk,
        total: entry['total'] is num ? (entry['total'] as num).toInt() : 0,
        best: best,
        missed: missedCount,
        examEvery: entry['examEvery'] is num ? (entry['examEvery'] as num).toInt() : 10,
        passScore: entry['passScore'] is num ? (entry['passScore'] as num).toInt() : quizPassScore,
      ));
    }
    return out;
  }
}

/// The Quiz part of the progress report: streams the student's
/// `quiz_progress` document (read by the student, staff and the linked
/// parent).
class QuizProgressSection extends StatefulWidget {
  const QuizProgressSection({super.key, required this.studentId, this.firestore});

  final String studentId;
  final FirebaseFirestore? firestore;

  @override
  State<QuizProgressSection> createState() => _QuizProgressSectionState();
}

class _QuizProgressSectionState extends State<QuizProgressSection> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _doc =
      (widget.firestore ?? ActiveFirebase.firestore)
          .collection('quiz_progress')
          .doc(widget.studentId)
          .snapshots()
          .noticeErrors();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _doc,
      builder: (context, snap) {
        if (snap.hasError) {
          return Text(friendlyError(snap.error!), style: TextStyle(color: AppColors.textSecondary));
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final data = snap.data!.data();
        final paths = QuizPathSummary.listFrom(data);
        if (paths.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(l.quizProgressNone, style: TextStyle(color: AppColors.textSecondary)),
          );
        }
        final when = data?['updatedAt'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in paths) QuizPathRow(path: p),
            if (when is Timestamp)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l.quizProgressLast(AppDates.day(when.toDate())),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
          ],
        );
      },
    );
  }
}

class QuizPathRow extends StatelessWidget {
  const QuizPathRow({super.key, required this.path});

  final QuizPathSummary path;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = path;
    final share = p.total > 0 ? (p.passed / p.total).clamp(0.0, 1.0) : 0.0;
    final secondary = TextStyle(color: AppColors.textSecondary, fontSize: 13);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('HSK ${p.hsk}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
              const SizedBox(width: 10),
              Expanded(child: Text(l.quizLevelsProgress(p.passed, p.total), style: secondary)),
              Icon(Icons.star_rounded, size: 18, color: AppColors.chipAmberFg),
              const SizedBox(width: 2),
              Text('${p.stars}', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 8,
              backgroundColor: AppColors.border,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 14,
            runSpacing: 2,
            children: [
              Text(l.quizProgressExams(p.examsPassed, p.examsTotal), style: secondary),
              if (p.missed > 0) Text(l.quizMistakesLeft(p.missed), style: secondary),
            ],
          ),
        ],
      ),
    );
  }
}
