import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/exercise_authoring_platform.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../models/question_bank_item.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import 'explanations_view_model.dart';
import 'question_bank_pictures.dart';
import 'question_bank_text.dart';

/// Every question of one worksheet with a box for why its answer is right
/// (owner 2026-12-22). The admin and the teacher who made the worksheet
/// write; other teachers read.
class ExplanationsPage extends StatefulWidget {
  const ExplanationsPage({
    super.key,
    required this.sheetKey,
    this.embedded = false,
  });

  /// `QuestionBankItem.sheetKey` of the worksheet.
  final String sheetKey;
  final bool embedded;

  @override
  State<ExplanationsPage> createState() => _ExplanationsPageState();
}

class _ExplanationsPageState extends State<ExplanationsPage> {
  late final _vm = ExplanationsViewModel(
    FirestoreExplanationsSource(context.read<FirestoreService>()),
    widget.sheetKey,
  );

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().appUser;
    return ExplanationsView(
      viewModel: _vm,
      embedded: widget.embedded,
      canEdit: (sheet) => ExerciseAuthoringPlatform.canEditBankSheet(user, sheet),
    );
  }
}

/// The page itself, without the services (widget tests use it).
class ExplanationsView extends StatelessWidget {
  const ExplanationsView({
    super.key,
    required this.viewModel,
    required this.canEdit,
    this.embedded = false,
  });

  final ExplanationsViewModel viewModel;
  final bool Function(QuestionBankSheet sheet) canEdit;
  final bool embedded;

  @override
  Widget build(BuildContext context) => DiscardGuard(
        isDirty: () => viewModel.dirty,
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) => _page(context),
        ),
      );

  Widget _page(BuildContext context) {
    final l = context.l10n;
    final vm = viewModel;
    final sheet = vm.sheet;
    final editable = sheet != null && canEdit(sheet);
    final changed = vm.changes.length;
    return ShellNestedPage(
      embedded: embedded,
      title: l.routeTitleExplanations,
      actions: [
        if (editable) ...[
          OutlinedButton.icon(
            onPressed: vm.saving ? null : () => _paste(context),
            icon: const Icon(Icons.content_paste_outlined, size: 18),
            label: Text(l.explanationsPaste),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: vm.saving || changed == 0 ? null : () => _save(context),
            icon: vm.saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(changed == 0
                ? l.explanationsSave
                : l.explanationsSaveCount(changed)),
          ),
        ],
      ],
      child: _body(context, sheet, editable),
    );
  }

  Widget _body(BuildContext context, QuestionBankSheet? sheet, bool editable) {
    final l = context.l10n;
    final vm = viewModel;
    if (sheet == null) {
      if (vm.error != null) {
        return EmptyState(
          icon: Icons.cloud_off_outlined,
          title: l.loadErrorNotice,
          subtitle: friendlyError(vm.error),
          action: FilledButton(
            onPressed: vm.listen,
            child: Text(l.testsTryAgain),
          ),
        );
      }
      return vm.loading
          ? const Center(child: CircularProgressIndicator())
          : EmptyState(
              icon: Icons.description_outlined,
              title: l.bankSheetRemovedTitle,
              subtitle: l.bankSheetRemovedSubtitle,
            );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      itemCount: sheet.count + 1,
      itemBuilder: (context, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: i == 0
                ? _header(context, sheet, editable)
                : _ExplanationCard(
                    key: ValueKey(sheet.items[i - 1].id),
                    number: sheet.numberAt(i - 1),
                    item: sheet.items[i - 1],
                    prompt: promptAt(sheet, i - 1),
                    text: vm.textOf(sheet.items[i - 1]),
                    onChanged: editable
                        ? (v) => vm.setText(sheet.items[i - 1], v)
                        : null,
                  ),
          ),
        ),
      ),
    );
  }

  /// The question's text. A reading text stored on every question of its
  /// group (`text\n\nquestion`) is shown on the first one only.
  static String promptAt(QuestionBankSheet sheet, int index) {
    final text = sheet.items[index].displayText.trim();
    if (index == 0) return text;
    final cut = text.lastIndexOf('\n\n');
    if (cut < 0) return text;
    final story = text.substring(0, cut + 2);
    return sheet.items[index - 1].displayText.trim().startsWith(story)
        ? text.substring(cut + 2)
        : text;
  }

  Widget _header(BuildContext context, QuestionBankSheet sheet, bool editable) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sheet.title == sheet.code
                ? sheet.title
                : '${sheet.title} · ${sheet.code}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l.explanationsCount(viewModel.done, sheet.count),
            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
          ),
          const SizedBox(height: 6),
          Text(
            editable ? l.explanationsPageHelp : l.explanationsReadOnly,
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final n = await viewModel.save();
      messenger.showSnackBar(SnackBar(content: Text(l.explanationsSaved(n))));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l.explanationsSaveFailed(friendlyError(e)))));
    }
  }

  Future<void> _paste(BuildContext context) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _PasteDialog(),
    );
    if (text == null || text.trim().isEmpty) return;
    final r = viewModel.paste(text);
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text([
        if (r.filled.isNotEmpty) l.explanationsPasted(r.filled.length),
        if (r.unknown.isNotEmpty)
          l.explanationsPasteUnknown(r.unknown.join(', ')),
        if (r.filled.isEmpty && r.unknown.isEmpty) l.explanationsPasteNone,
      ].join(' ')),
    ));
  }
}

class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.explanationsPaste),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: 6,
          maxLines: 16,
          decoration: InputDecoration(
            hintText: '1. …\n2. …\n12. …',
            helperText: l.explanationsPasteHint,
            helperMaxLines: 4,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l.explanationsPasteFill),
        ),
      ],
    );
  }
}

class _ExplanationCard extends StatefulWidget {
  const _ExplanationCard({
    super.key,
    required this.number,
    required this.item,
    required this.prompt,
    required this.text,
    required this.onChanged,
  });

  final int number;
  final QuestionBankItem item;
  final String prompt;
  final String text;

  /// Null = read only.
  final ValueChanged<String>? onChanged;

  @override
  State<_ExplanationCard> createState() => _ExplanationCardState();
}

class _ExplanationCardState extends State<_ExplanationCard> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(_ExplanationCard old) {
    super.didUpdateWidget(old);
    // Pasted, or changed by someone else.
    if (widget.text != _controller.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final q = widget.item.question;
    final onChanged = widget.onChanged;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.number}. '
            '${widget.prompt.isEmpty ? l.bankSheetNoPrompt : widget.prompt}',
            style: AppTextStyles.question.copyWith(color: AppColors.navy),
          ),
          const SizedBox(height: 4),
          Text(
            QuestionBankText.answerLine(l, widget.item),
            style: AppTextStyles.questionDetail,
          ),
          if (q.imageUrl.isNotEmpty || q.optionImageUrls.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: QuestionPictures(question: q),
            ),
          const SizedBox(height: 10),
          if (onChanged != null)
            TextField(
              controller: _controller,
              onChanged: onChanged,
              minLines: 1,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: l.bankEditorExplanationOptional,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            )
          else if (widget.text.trim().isNotEmpty)
            Text(widget.text.trim(), style: const TextStyle(height: 1.4)),
        ],
      ),
    );
  }
}
