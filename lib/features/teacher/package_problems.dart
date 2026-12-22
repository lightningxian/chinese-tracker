import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/l10n.dart';
import '../../services/package_check.dart';
import '../question_bank/question_bank_sheet_screen.dart';

/// What is still missing in a package (owner 2026-12-22): each worksheet or
/// question with its numbers, and a button that opens the worksheet.
class PackageProblemsList extends StatelessWidget {
  const PackageProblemsList({
    super.key,
    required this.problems,
    required this.ownerId,
    this.onReturn,
  });

  final List<PackageProblem> problems;

  /// For [QuestionBankSheetScreen]: the bank the worksheet belongs to.
  final String ownerId;

  /// Called when the worksheet page is closed again: the answers may be in.
  final VoidCallback? onReturn;

  Future<void> _open(BuildContext context, String sheetCode) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            QuestionBankSheetScreen(ownerId: ownerId, sheetKey: sheetCode),
      ),
    );
    onReturn?.call();
  }

  static String _what(AppLocalizations l, PackageProblem p) => [
        if (p.missingAnswers.isNotEmpty)
          p.isSheet
              ? l.packageProblemAnswers(
                  p.missingAnswers.length, p.missingAnswers.join(', '))
              : l.packageProblemAnswerSingle,
        if (p.missingRecording) l.packageProblemRecording,
      ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in problems)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                Text(_what(l, p),
                    style:
                        TextStyle(fontSize: 13, color: AppColors.textPrimary)),
                if (p.sheetCode.isNotEmpty)
                  TextButton(
                    onPressed: () => _open(context, p.sheetCode),
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36)),
                    child: Text(l.packageProblemOpenSheet),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "Not ready for students yet" with the list above. [canBeDraft] adds that
/// the exercise may be kept as a draft for now.
Future<void> showPackageProblems(
  BuildContext context, {
  required List<PackageProblem> problems,
  required String ownerId,
  bool canBeDraft = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final l = context.l10n;
      return AlertDialog(
        title: Text(l.packageProblemTitle),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.packageProblemBody),
                PackageProblemsList(problems: problems, ownerId: ownerId),
                if (canBeDraft) ...[
                  const SizedBox(height: 12),
                  Text(l.packageProblemOrDraft,
                      style: TextStyle(color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonOk),
          ),
        ],
      );
    },
  );
}

/// "Missing answers (5)" and "Needs recording" on a worksheet row.
class PackageReadinessChips extends StatelessWidget {
  const PackageReadinessChips({
    super.key,
    required this.missingAnswers,
    required this.missingRecording,
  });

  final int missingAnswers;
  final bool missingRecording;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (missingAnswers > 0) _chip(l.packageMissingAnswers(missingAnswers)),
        if (missingRecording) _chip(l.bankNeedsRecording),
      ],
    );
  }

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.chipAmberBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: AppColors.chipAmberFg,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
