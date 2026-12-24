import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_type.dart';
import '../../services/exercise_book/exercise_book.dart';
import '../../services/firestore_service.dart';
import '../../services/question_bank_media_service.dart';
import 'exercise_book_check_view_model.dart';
import 'question_bank_text.dart';

part 'exercise_book_check_question.dart';

/// Last check of a scanned Exercise Book (owner 2026-12-24): its worksheets
/// with their answers, looked over and saved to the bank all at once. Closes
/// with the codes of the saved worksheets (`List<String>`), or null when
/// nothing was saved. Tests pass [source].
class ExerciseBookCheckScreen extends StatefulWidget {
  const ExerciseBookCheckScreen({
    super.key,
    required this.book,
    required this.ownerId,
    this.source,
  });

  final ExerciseBook book;
  final String ownerId;
  final ExerciseBookBankSource? source;

  @override
  State<ExerciseBookCheckScreen> createState() =>
      _ExerciseBookCheckScreenState();
}

class _ExerciseBookCheckScreenState extends State<ExerciseBookCheckScreen> {
  late final _vm = ExerciseBookCheckViewModel(
    widget.book,
    widget.ownerId,
    widget.source ??
        FirestoreExerciseBookBankSource(
          context.read<FirestoreService>(),
          context.read<QuestionBankMediaService>(),
          widget.ownerId,
        ),
  );

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  /// Every way out comes here (Cancel, the arrow, the browser's Back), so
  /// what was saved before an error always reaches the caller. DiscardGuard
  /// closes without a result, so the page asks its question itself.
  Future<void> _close() async {
    if (_vm.saving) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            context.l10n.bookCheckSaving(_vm.saveDone, _vm.saveTotal)),
      ));
      return;
    }
    if (_vm.dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    final saved = _vm.savedCodes;
    Navigator.of(context).pop(saved.isEmpty ? null : saved);
  }

  Future<void> _save() async {
    // A half-typed answer is in the view model already; closing the keyboard
    // shows the bar with the progress.
    FocusScope.of(context).unfocus();
    final codes = await _vm.save();
    if (!mounted || _vm.failedSheet != null || codes.isEmpty) return;
    // Answers filled in on a worksheet that was not ticked are not saved.
    if (_vm.dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    Navigator.of(context).pop(codes);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => Scaffold(
            backgroundColor: AppColors.surface,
            appBar: AppBar(
              title: Text(context.l10n.bookCheckTitle),
              backgroundColor: AppColors.card,
              foregroundColor: AppColors.navy,
              elevation: 0,
            ),
            body: _list(),
            bottomNavigationBar: _BottomBar(
              vm: _vm,
              onClose: _close,
              onSave: _save,
            ),
          ),
        ),
      );

  /// One flat list, so only what is on the screen is built: the top card,
  /// each worksheet, and the questions of the opened ones.
  Widget _list() {
    final rows = <(int, int?)>[
      for (var s = 0; s < _vm.sheets.length; s++) ...[
        (s, null),
        if (_vm.isOpen(s))
          for (var q = 0; q < _vm.sheets[s].questions.length; q++) (s, q),
      ],
    ];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      itemCount: rows.length + 1,
      itemBuilder: (context, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: switch (i == 0 ? null : rows[i - 1]) {
              null => _BookCard(vm: _vm),
              (final s, null) => _SheetCard(key: ValueKey(s), vm: _vm, s: s),
              (final s, final int q) =>
                _QuestionCard(key: ValueKey((s, q)), vm: _vm, s: s, q: q),
            },
          ),
        ),
      ),
    );
  }
}

/// A line with an icon in front, for good news, warnings and notes.
class _NoteLine extends StatelessWidget {
  const _NoteLine(this.icon, this.color, this.text);

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
          ],
        ),
      );
}

/// The book as a whole: what was found, what is missing, the level.
class _BookCard extends StatelessWidget {
  const _BookCard({required this.vm});

  final ExerciseBookCheckViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final book = vm.book;
    final missing = vm.missingCount;
    final amber = AppColors.chipAmberFg;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            book.title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              l.bookCheckSheets(vm.sheets.length),
              QuestionBankText.questionCount(l, vm.questionCount),
              if (!vm.teacherMarked) l.bookCheckAnswersFound(vm.answerCount),
            ].join(' · '),
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          if (vm.teacherMarked)
            _NoteLine(Icons.edit_note_outlined, AppColors.navy,
                l.bookCheckTeacherMarks)
          else if (missing == 0)
            _NoteLine(Icons.check_circle_outline, AppColors.success,
                l.bookCheckAllAnswered)
          else
            _NoteLine(Icons.warning_amber_rounded, amber,
                l.bookCheckMissingAnswers(missing)),
          if (book.keyFromOtherBook)
            _NoteLine(
                Icons.warning_amber_rounded, amber, l.bookCheckKeyOtherBook),
          if (book.unreadPages.isNotEmpty)
            _NoteLine(Icons.warning_amber_rounded, amber,
                l.bookCheckUnreadPages(numberRanges(book.unreadPages))),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  initialValue: vm.level,
                  decoration: InputDecoration(
                    labelText: l.commonHskLevel,
                    isDense: true,
                  ),
                  items: [
                    for (final level in AppConstants.hskLevels)
                      DropdownMenuItem(value: level, child: Text(level)),
                  ],
                  onChanged: vm.saving
                      ? null
                      : (level) => vm.level = level ?? vm.level,
                ),
              ),
              TextButton(
                onPressed: vm.saving ? null : () => vm.tickAll(true),
                child: Text(l.bookCheckTickAll),
              ),
              TextButton(
                onPressed: vm.saving ? null : () => vm.tickAll(false),
                child: Text(l.bookCheckUntickAll),
              ),
            ],
          ),
          if (vm.loadError != null) ...[
            _NoteLine(
              Icons.cloud_off_outlined,
              AppColors.error,
              '${l.bookCheckLoadFailed} ${friendlyError(vm.loadError)}',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: vm.load,
                child: Text(l.testsTryAgain),
              ),
            ),
          ] else if (!vm.loaded)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l.bookCheckLoading)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One worksheet, closed: what it holds and what to look at.
class _SheetCard extends StatelessWidget {
  const _SheetCard({super.key, required this.vm, required this.s});

  final ExerciseBookCheckViewModel vm;
  final int s;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sheet = vm.sheets[s];
    final usage = vm.usageOf(s);
    final saved = vm.isSaved(s);
    final open = vm.isOpen(s);
    final missing = vm.missingIn(s);
    final replaces = !saved && usage == null && vm.bankCount(s) > 0;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 14),
      onTap: () => vm.toggleOpen(s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (saved)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(Icons.check_circle, color: AppColors.success),
            )
          else
            Checkbox(
              value: vm.isTicked(s),
              semanticLabel: sheet.title,
              onChanged: vm.canTick(s)
                  ? (ticked) => vm.setTicked(s, ticked ?? false)
                  : null,
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sheet.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${sheet.code} · '
                    '${QuestionBankText.questionCount(l, sheet.questions.length)}',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  if (saved || usage != null || replaces || missing > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (saved)
                            StatusPill(
                                label: l.bookCheckSaved,
                                color: AppColors.success),
                          if (usage != null)
                            StatusPill(
                                label: l.bookCheckInUse,
                                color: AppColors.error),
                          if (replaces)
                            StatusPill(
                                label: l.bookCheckInBank,
                                color: AppColors.navy),
                          if (missing > 0)
                            StatusPill(
                                label: l.bookCheckWithoutAnswer(missing),
                                color: AppColors.chipAmberFg),
                        ],
                      ),
                    ),
                  if (usage != null)
                    _NoteLine(Icons.lock_outline, AppColors.error,
                        l.bookCheckInUseHelp(usage.names)),
                  if (replaces)
                    _NoteLine(Icons.info_outline, AppColors.navy,
                        l.bookCheckInBankHelp(vm.bankCount(s))),
                  for (final issue in vm.issuesOf(s))
                    _NoteLine(Icons.warning_amber_rounded,
                        AppColors.chipAmberFg, issueText(l, issue)),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: open ? l.bookCheckHide : l.bookCheckShow,
            onPressed: () => vm.toggleOpen(s),
            icon: Icon(open ? Icons.expand_less : Icons.expand_more),
          ),
        ],
      ),
    );
  }
}

/// `[1, 2, 3, 7]` → `1-3, 7`.
String numberRanges(List<int> numbers) {
  final sorted = {...numbers}.toList()..sort();
  final out = <String>[];
  for (var i = 0; i < sorted.length; i++) {
    final from = sorted[i];
    while (i + 1 < sorted.length && sorted[i + 1] == sorted[i] + 1) {
      i++;
    }
    out.add(from == sorted[i] ? '$from' : '$from-${sorted[i]}');
  }
  return out.join(', ');
}

/// What the reader was not sure about, in plain words.
String issueText(AppLocalizations l, BookIssue issue) {
  final numbers = numberRanges(issue.numbers);
  return switch (issue.kind) {
    BookIssueKind.missingAnswer => l.bookCheckIssueMissingAnswer(numbers),
    BookIssueKind.answerNotMatched => l.bookCheckIssueNotMatched(numbers),
    BookIssueKind.missingQuestion => l.bookCheckIssueMissingQuestion(numbers),
    BookIssueKind.missingChoices => l.bookCheckIssueMissingChoices(numbers),
    BookIssueKind.missingPicture => l.bookCheckIssueMissingPicture(numbers),
    BookIssueKind.leftOut => l.bookCheckIssueLeftOut(numbers),
    BookIssueKind.extraTask => l.bookCheckIssueExtraTask,
    BookIssueKind.extraAnswers => l.bookCheckIssueExtraAnswers(numbers),
  };
}

/// Close and save, with the progress and what went wrong above them.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.vm,
    required this.onClose,
    required this.onSave,
  });

  final ExerciseBookCheckViewModel vm;
  final VoidCallback onClose;
  final VoidCallback onSave;

  /// Why the last save stopped, or null.
  String? _failure(AppLocalizations l) {
    final s = vm.failedSheet;
    if (s == null) return null;
    final title = vm.sheets[s].title;
    final what = vm.saveError == null
        ? l.bookCheckSaveInUse(title, vm.usageOf(s)?.names ?? '')
        : l.bookCheckSaveFailed(title, friendlyError(vm.saveError));
    return vm.toSave.isEmpty ? what : '$what ${l.bookCheckSaveFailedNext}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final failure = _failure(l);
    return Material(
      color: AppColors.card,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (vm.saving) ...[
                LinearProgressIndicator(
                    value: vm.saveDone == 0
                        ? null
                        : vm.saveDone / vm.saveTotal),
                const SizedBox(height: 8),
                Text(l.bookCheckSaving(vm.saveDone, vm.saveTotal)),
                const SizedBox(height: 8),
              ] else if (failure != null) ...[
                _NoteLine(Icons.error_outline, AppColors.error, failure),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  TextButton(
                    onPressed: vm.saving ? null : onClose,
                    child: Text(vm.savedCodes.isEmpty
                        ? l.commonCancel
                        : l.bookCheckClose),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: vm.canSave ? onSave : null,
                        icon: const Icon(Icons.library_add_outlined, size: 18),
                        label: Text(
                          vm.tickedSheets == 0
                              ? l.bookCheckAddNone
                              : l.bookCheckAdd(
                                  l.bookCheckSheets(vm.tickedSheets),
                                  QuestionBankText.questionCount(
                                      l, vm.tickedQuestions),
                                ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
