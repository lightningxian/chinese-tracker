import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../services/bank_usage.dart';
import '../../services/firestore_service.dart';

/// Deletes bank questions after asking (owner 2026-12-22): exercises and
/// tests read the bank live, so when one still uses these [sheets] or
/// [questionIds] nothing is deleted and a list names them. Returns true
/// when the questions were deleted. Tests pass [source] and [delete].
Future<bool> deleteFromBank(
  BuildContext context, {
  required String title,
  required String body,
  required List<String> sheets,
  required List<String> questionIds,
  BankUsageSource? source,
  Future<void> Function(List<String> ids)? delete,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final remove =
      delete ?? context.read<FirestoreService>().deleteQuestionBankItems;
  try {
    final usage =
        await bankUsage(sheets: sheets, questionIds: questionIds, source: source);
    if (!context.mounted) return false;
    if (!usage.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (_) => BankInUseDialog(usage: usage),
      );
      return false;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.bankDelete),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await remove(questionIds);
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.bankDeleteFailed(friendlyError(e)))),
    );
    return false;
  }
}

/// "Still in use": the exercises and test codes that hold the questions.
class BankInUseDialog extends StatelessWidget {
  const BankInUseDialog({super.key, required this.usage});

  final BankUsage usage;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    List<Widget> group(IconData icon, String heading, List<BankUser> users) => [
          if (users.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.navy),
                const SizedBox(width: 8),
                Text(heading,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.navy)),
              ],
            ),
            for (final u in users)
              Padding(
                padding: const EdgeInsets.only(left: 26, top: 4),
                child: Text(u.name),
              ),
          ],
        ];
    return AlertDialog(
      title: Text(l.bankInUseTitle),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.bankInUseBody, style: const TextStyle(height: 1.4)),
              ...group(Icons.assignment_outlined,
                  l.bankInUseExercises(usage.exercises.length), usage.exercises),
              ...group(Icons.qr_code_2_outlined,
                  l.bankInUseTestCodes(usage.testCodes.length), usage.testCodes),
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
  }
}
