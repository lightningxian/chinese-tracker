import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_review.dart';
import '../../services/auth_service.dart';
import 'exercise_result_view.dart';
import 'exercise_review_view_model.dart';

/// One saved attempt opened again: by the student, their linked parent, or
/// staff ([staff] = inside the admin or teacher shell, which has the title
/// bar). Shows `ExerciseResultView` with `ExercisePlayService.getReview`.
class ExerciseReviewPage extends StatefulWidget {
  const ExerciseReviewPage({
    super.key,
    required this.resultId,
    this.staff = false,
    this.source,
  });

  final String resultId;
  final bool staff;

  /// For tests; the functions when null.
  final ExerciseReviewSource? source;

  @override
  State<ExerciseReviewPage> createState() => _ExerciseReviewPageState();
}

class _ExerciseReviewPageState extends State<ExerciseReviewPage> {
  late ExerciseReviewViewModel _vm = _open();

  ExerciseReviewViewModel _open() => ExerciseReviewViewModel(
        resultId: widget.resultId,
        source: widget.source ?? ServerExerciseReviewSource(),
      )..load();

  @override
  void didUpdateWidget(ExerciseReviewPage old) {
    super.didUpdateWidget(old);
    // The same page for another attempt (a notice tapped while it is open).
    if (old.resultId != widget.resultId) {
      _vm.dispose();
      _vm = _open();
    }
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ShellNestedPage(
        embedded: widget.staff,
        title: context.l10n.routeTitleExerciseReview,
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final data = _vm.data;
            if (data != null) return _review(context, data);
            if (_vm.error == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final l = context.l10n;
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: l.reviewLoadFailed,
              subtitle: _errorText(l, _vm.error!),
              action: FilledButton.icon(
                onPressed: _vm.load,
                icon: const Icon(Icons.refresh),
                label: Text(l.exercisePlayTryAgain),
              ),
            );
          },
        ),
      );

  Widget _review(BuildContext context, ExerciseReviewData data) {
    // Only the student who answered gets the buttons to practise again.
    final mine = !widget.staff && context.read<AuthService>().appUser?.uid == data.studentId;
    return ExerciseResultView(
      key: ValueKey(data.resultId),
      data: data,
      reopened: true,
      staff: !mine,
      onDone: () => Navigator.maybePop(context),
      onTryAgain: mine && !data.isExam && data.exerciseId.isNotEmpty
          ? () => context.push('/student/exercise/${data.exerciseId}')
          : null,
      onPractiseWrong: mine
          ? () => context.push(Uri(
                path: '/student/mistakes',
                queryParameters: {'result': data.resultId},
              ).toString())
          : null,
    );
  }

  static String _errorText(AppLocalizations l, Object error) {
    if (error is FirebaseFunctionsException) {
      final details = error.details;
      if (details is Map && details['reason'] == 'attempt-open') return l.reviewAttemptOpen;
    }
    return friendlyError(error);
  }
}
