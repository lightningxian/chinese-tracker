import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/build_flags.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pinyin_tones.dart';
import '../../core/widgets/app_card.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/hsk_paper_draft.dart';
import '../../models/paper_proof_record.dart';
import '../../models/question_bank_item.dart';
import '../../services/auth_service.dart';
import '../../services/hsk_paper/hsk_paper_import.dart';
import '../../services/hsk_paper/hsk_paper_reader.dart';
import '../../services/hsk_paper/paper_draft_service.dart';
import '../../services/hsk_paper/paper_image_ops.dart';
import '../../services/hsk_paper/paper_truth.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/utils/load_errors.dart';

part 'hsk_paper_proofread_view_model.dart';
part 'hsk_paper_proofread_pages.dart';
part 'hsk_paper_proofread_slot_editor.dart';
part 'hsk_paper_proofread_answers.dart';

/// Proofreading: page by page, the page picture on one side and the
/// questions read from it on the other; flagged slots first; the counts
/// against the format on top. Nothing the reader returned is hidden.
class HskPaperProofreadScreen extends StatelessWidget {
  const HskPaperProofreadScreen({
    super.key,
    required this.viewModel,
    required this.ownerId,
    required this.upload,
  });

  final HskPaperProofreadViewModel viewModel;
  final String ownerId;
  final Future<String> Function(Uint8List png, String name) upload;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: viewModel,
      child: _ProofreadView(ownerId: ownerId, upload: upload),
    );
  }
}

class _ProofreadView extends StatelessWidget {
  const _ProofreadView({required this.ownerId, required this.upload});

  final String ownerId;
  final Future<String> Function(Uint8List png, String name) upload;

  Future<void> _compare(BuildContext context) async {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
    final bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null || !context.mounted) return;
    PaperMeasure measure;
    try {
      measure = PaperMeasure.compare(
        vm.draft,
        PaperTruth.parse(utf8.decode(bytes)),
        seconds: vm.readSeconds.toDouble(),
      );
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.paperCompareFailed(friendlyError(e)))));
      return;
    }
    debugPrint('paper reader measure: ${measure.summary()}');
    final wrong = [
      for (final c in measure.checks)
        if (!c.right) '${c.flagged ? '' : '!'}${c.number} (${c.wrong.join(', ')})',
    ];
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.paperCompareTruth),
        content: SingleChildScrollView(
          child: Text([
            l.paperCompareSummary(measure.right, measure.total, measure.flagged,
                measure.wrongNotFlagged, vm.readSeconds),
            if (wrong.isNotEmpty) l.paperCompareWrong(wrong.join(' · ')),
          ].join('\n\n')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.commonOk)),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context) async {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    final unsavable = vm.unsavable;
    if (unsavable.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.paperUnsavableTitle),
          content: Text(l.paperUnsavableBody(unsavable.join(', '))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.paperKeepChecking),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.paperSaveAnyway),
            ),
          ],
        ),
      );
      if (go != true || !context.mounted) return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final items = await vm.buildItems(
        user: context.read<AuthService>().appUser,
        ownerId: ownerId,
        upload: upload,
        pictureLabel: l.paperUploadingPicture,
      );
      final record = vm.record();
      navigator.pop(HskProofreadResult(
        items: [for (final i in items) i.copyWith(paperRecord: record)],
        untouched: vm.draft.slots.length - vm.edited.length,
        total: vm.draft.slots.length,
        duration: DateTime.now().difference(vm.startedAt),
      ));
    } catch (e) {
      // Owner 2026-11-24: show the whole error (to copy) and keep the work.
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      final draft = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.paperSaveFailedTitle),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.paperSaveFailedBody),
                const SizedBox(height: 10),
                SelectableText(friendlyError(e),
                    style: TextStyle(color: AppColors.error, fontFamily: 'monospace', fontSize: 12)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.discardKeepEditing)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.paperSaveDraft)),
          ],
        ),
      );
      if (draft == true && context.mounted) await _saveDraft(context);
    }
  }

  @override
  Widget build(BuildContext context) =>
      // Owner 2026-11-24: a scan is unsaved work as soon as it is read;
      // leaving asks: keep editing, save as a draft, or discard.
      PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final vm = context.read<HskPaperProofreadViewModel>();
          if (vm.saving) return;
          final navigator = Navigator.of(context);
          final choice = await _askLeave(context);
          if (choice == 'discard') {
            navigator.pop();
          } else if (choice == 'draft' && context.mounted) {
            if (await _saveDraft(context)) navigator.pop();
          }
        },
        child: _buildEditor(context),
      );

  Future<String?> _askLeave(BuildContext context) {
    final l = context.l10n;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.paperLeaveTitle),
        content: Text(l.paperLeaveBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.discardKeepEditing)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l.discardConfirm),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'draft'),
            child: Text(l.paperSaveDraft),
          ),
        ],
      ),
    );
  }

  Future<bool> _saveDraft(BuildContext context) async {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await vm.saveDraft(context.read<AuthService>().appUser?.name ?? '');
      messenger.showSnackBar(SnackBar(content: Text(l.paperDraftSaved)));
      return true;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.paperDraftFailed(friendlyError(e)))));
      return false;
    }
  }

  Widget _buildEditor(BuildContext context) {
    final l = context.l10n;
    final vm = context.watch<HskPaperProofreadViewModel>();
    final draft = vm.draft;
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final slots = vm.visible;
    final list = ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (draft.standardCourse) ...[
          _ContextCard(draft: draft),
          const SizedBox(height: 10),
        ],
        if (!vm.onlyFlagged && vm.unplaced.isNotEmpty) ...[
          Text(
            l.paperUnplaced(vm.unplaced.map((s) => s.number).join(', ')),
            style: TextStyle(color: AppColors.chipAmberFg),
          ),
          const SizedBox(height: 8),
        ],
        if (slots.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l.paperNothingOnPage,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        for (final (i, s) in slots.indexed) ...[
          if ((s.form == HskForm.matching || s.form == HskForm.wordBank) &&
              (i == 0 ||
                  slots[i - 1].section != s.section ||
                  slots[i - 1].form != s.form))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SharedChoicesCard(
                key: ValueKey('shared-${s.section}-${s.form}'),
                slot: s,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SlotEditor(
              key: ObjectKey(s),
              slot: s,
            ),
          ),
        ],
        if (!vm.onlyFlagged)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => vm.addSlotOnPage(vm.selectedPage),
              icon: const Icon(Icons.add),
              label: Text(l.paperAddQuestionHere),
            ),
          ),
      ],
    );
    final pageView = _PageView(page: vm.page, wide: wide);
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.navy,
        title: Text(l.paperProofreadTitle(
            draft.code.isEmpty ? '—' : draft.code)),
        actions: [
          // Emulator builds only (Build 1C, Must 1): the reader measured
          // against a truth file (the practice paper's, or a proofread
          // worksheet saved with Download text).
          if (BuildFlags.useEmulators)
            IconButton(
              onPressed: () => _compare(context),
              icon: const Icon(Icons.rule_outlined),
              tooltip: l.paperCompareTruth,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: vm.saving || vm.savingDraft ? null : () => _saveDraft(context),
              icon: vm.savingDraft
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.bookmark_add_outlined, size: 18),
              label: Text(l.paperSaveDraft),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: vm.saving ? null : () => _save(context),
              icon: vm.saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(vm.saving && vm.savingDetail.isNotEmpty
                  ? vm.savingDetail
                  : l.paperSaveWorksheet),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CountsBar(draft: draft),
          Expanded(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: pageView),
                      VerticalDivider(width: 1, color: AppColors.border),
                      Expanded(flex: 6, child: list),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 280, child: pageView),
                      Divider(height: 1, color: AppColors.border),
                      Expanded(child: list),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

String _letter(int i) => String.fromCharCode(65 + i);
