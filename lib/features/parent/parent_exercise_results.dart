import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/exercise_utils.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/exercise_results_list.dart';
import '../../core/widgets/first_load.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_result.dart';
import '../../services/firestore_service.dart';

/// The child's latest exercise results on the parent's first tab. A tap opens
/// the answers and the review (owner 2026-12-22, "save answers").
class ParentExerciseResults extends StatefulWidget {
  const ParentExerciseResults({super.key, required this.childId, this.results});

  final String childId;

  /// Results to show instead of the live list (tests).
  final Stream<List<ExerciseResult>>? results;

  /// Shown before **Show all**.
  static const firstRows = 5;

  @override
  State<ParentExerciseResults> createState() => _ParentExerciseResultsState();
}

class _ParentExerciseResultsState extends State<ParentExerciseResults> {
  late final Stream<List<ExerciseResult>> _results = widget.results ??
      context.read<FirestoreService>().watchStudentExerciseResults(widget.childId);
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return StreamBuilder<List<ExerciseResult>>(
      stream: _results,
      builder: (context, snap) {
        if (snap.hasError) {
          return Text(friendlyError(snap.error!),
              style: TextStyle(color: AppColors.error));
        }
        if (snap.firstLoad) return const LoadingBlock(lines: 2);
        final results = ExerciseUtils.newestFirst(snap.data ?? const []);
        if (results.isEmpty) {
          return Text(l.parentOverviewNoGrades,
              style: TextStyle(color: AppColors.textSecondary));
        }
        final shown =
            _all ? results : results.take(ParentExerciseResults.firstRows);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ExerciseResultTile(
                  result: r,
                  onTap: () => context.push('/parent/exercise-result/${r.id}'),
                ),
              ),
            if (!_all && results.length > ParentExerciseResults.firstRows)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text(l.progressShowAll(results.length)),
              ),
          ],
        );
      },
    );
  }
}
