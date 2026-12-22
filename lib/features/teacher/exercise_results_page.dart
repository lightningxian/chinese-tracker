import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_data_table.dart';
import '../../core/widgets/exercise_results_list.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_result.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../question_bank/question_bank_sheet_screen.dart';
import '../question_bank/question_bank_text.dart';
import 'exercise_results_view_model.dart';

/// Who did one exercise and how it went (owner 2026-12-22): **Students**
/// (who is late, waiting or done, with a Remind button) and **Questions**
/// (hardest first, from every student's first try).
class ExerciseResultsPage extends StatefulWidget {
  const ExerciseResultsPage({
    super.key,
    required this.exerciseId,
    this.embedded = false,
    this.source,
  });

  final String exerciseId;
  final bool embedded;

  /// For tests; Firebase when null.
  final ExerciseResultsSource? source;

  @override
  State<ExerciseResultsPage> createState() => _ExerciseResultsPageState();
}

class _ExerciseResultsPageState extends State<ExerciseResultsPage> {
  late final _vm = ExerciseResultsViewModel(
    widget.source ??
        FirebaseExerciseResultsSource(context.read<FirestoreService>()),
    widget.exerciseId,
  );

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _remind() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final r = await _vm.remind();
      messenger.showSnackBar(SnackBar(
        content: Text([
          l.exResultsReminded(r.sent),
          if (r.skipped > 0) l.exResultsRemindSkipped(r.skipped),
        ].join(' ')),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  void _openAttempt(ExerciseResult result) {
    final base = GoRouterState.of(context).uri.path.startsWith('/admin')
        ? '/admin'
        : '/teacher';
    context.push('$base/exercise-result/${Uri.encodeComponent(result.id)}');
  }

  /// One attempt opens at once; several are listed first.
  Future<void> _openStudent(StudentResultRow row) async {
    if (row.attempts.isEmpty) return;
    if (row.attempts.length == 1) return _openAttempt(row.attempts.single);
    final picked = await showModalBottomSheet<ExerciseResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _AttemptsSheet(row: row),
    );
    if (picked != null && mounted) _openAttempt(picked);
  }

  void _openSheet(String sheetKey) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => QuestionBankSheetScreen(
          ownerId: AppConstants.contentTeacherId(
              context.read<AuthService>().appUser!),
          sheetKey: sheetKey,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => ShellNestedPage(
          embedded: widget.embedded,
          title: context.l10n.routeTitleExerciseResults,
          child: _body(context),
        ),
      );

  Widget _body(BuildContext context) {
    final l = context.l10n;
    if (_vm.loading) return const Center(child: CircularProgressIndicator());
    if (_vm.error != null) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: friendlyError(_vm.error),
        subtitle: '',
        action: FilledButton(
            onPressed: _vm.load, child: Text(l.exercisePlayTryAgain)),
      );
    }
    final exercise = _vm.exercise;
    if (exercise == null) {
      return EmptyState(
        icon: Icons.fitness_center_outlined,
        title: l.exResultsNotFound,
        subtitle: '',
      );
    }
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              [
                exercise.title,
                if ((exercise.level ?? '').isNotEmpty) exercise.level!,
                if (!exercise.isPublished) l.teacherExDraft,
              ].join(' · '),
              style: AppTextStyles.question.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          TabBar(
            labelColor: AppColors.navy,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.navy,
            tabs: [
              Tab(text: l.exResultsTabStudents),
              Tab(text: l.exResultsTabQuestions),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _StudentsTab(vm: _vm, onOpen: _openStudent, onRemind: _remind),
                _QuestionsTab(rows: _vm.questions, onOpenSheet: _openSheet),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _nameOf(AppLocalizations l, StudentResultRow row) =>
    row.name.isEmpty ? l.exerciseCardUnknownStudent : row.name;

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.status);
  final StudentResultStatus status;

  static String text(AppLocalizations l, StudentResultStatus status) =>
      switch (status) {
        StudentResultStatus.late => l.exResultsLate,
        StudentResultStatus.notFinished => l.exResultsNotFinished,
        StudentResultStatus.waiting => l.exResultsWaiting,
        StudentResultStatus.done => l.exResultsDone,
      };

  @override
  Widget build(BuildContext context) => StatusPill(
        label: text(context.l10n, status),
        color: switch (status) {
          StudentResultStatus.late => AppColors.error,
          StudentResultStatus.notFinished => AppColors.textSecondary,
          StudentResultStatus.waiting => AppColors.chipAmberFg,
          StudentResultStatus.done => AppColors.success,
        },
      );
}

/// The score of an attempt; one that waits for a teacher has none yet.
Widget _scoreOf(BuildContext context, ExerciseResult? r) => r == null
    ? const Text('—')
    : r.isPending
        ? Tooltip(
            message: context.l10n.exResultsWaiting,
            child: Icon(Icons.hourglass_top,
                size: 18, color: AppColors.chipAmberFg),
          )
        : ScoreBadge(score: r.score);

class _StudentsTab extends StatelessWidget {
  const _StudentsTab({
    required this.vm,
    required this.onOpen,
    required this.onRemind,
  });

  final ExerciseResultsViewModel vm;
  final ValueChanged<StudentResultRow> onOpen;
  final VoidCallback onRemind;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (vm.students.isEmpty) {
      return EmptyState(
        icon: Icons.people_outline,
        title: l.exResultsNotAssigned,
        subtitle: l.exResultsNotAssignedHint,
      );
    }
    final remind = vm.toRemind.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: Text(l.exResultsCount(l.exResultsAll, vm.students.length)),
              selected: vm.group == null,
              onSelected: (_) => vm.setGroup(null),
            ),
            for (final s in StudentResultStatus.values)
              ChoiceChip(
                label: Text(
                    l.exResultsCount(_StatusLabel.text(l, s), vm.countOf(s))),
                selected: vm.group == s,
                onSelected: (_) => vm.setGroup(s),
              ),
            if (remind > 0)
              Tooltip(
                message: l.exResultsRemindHint,
                child: FilledButton.icon(
                  onPressed: vm.reminding || vm.reminded ? null : onRemind,
                  style:
                      FilledButton.styleFrom(backgroundColor: AppColors.navy),
                  icon: const Icon(Icons.notifications_active_outlined,
                      size: 18),
                  label: Text(l.exResultsRemind(remind)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        AppDataTable<StudentResultRow>(
          rows: vm.shownStudents,
          onRowTap: onOpen,
          empty: EmptyState(
            icon: Icons.people_outline,
            title: l.exResultsNobodyHere,
            subtitle: '',
          ),
          columns: [
            AppTableColumn(
              id: 'name',
              label: l.exResultsStudent,
              flex: 2,
              cell: (row) => _name(l, row),
            ),
            AppTableColumn(
              id: 'status',
              label: l.teacherExStatus,
              width: 168,
              cell: (row) => Align(
                alignment: Alignment.centerLeft,
                child: _StatusLabel(row.status),
              ),
            ),
            AppTableColumn(
              id: 'due',
              label: l.teacherExDue,
              width: 108,
              cell: (row) => Text(
                  row.dueDate == null ? '—' : AppDates.day(row.dueDate!)),
            ),
            AppTableColumn(
              id: 'first',
              label: l.exResultsFirstTry,
              width: 108,
              alignment: Alignment.center,
              cell: (row) => _scoreOf(context, row.first),
            ),
            AppTableColumn(
              id: 'best',
              label: l.exResultsBest,
              width: 96,
              alignment: Alignment.center,
              cell: (row) => row.best == null
                  ? const Text('—')
                  : ScoreBadge(score: row.best!),
            ),
            AppTableColumn(
              id: 'tries',
              label: l.exResultsTries,
              width: 84,
              alignment: Alignment.center,
              cell: (row) => Text('${row.attempts.length}'),
            ),
          ],
          mobileCardBuilder: (row) => _card(context, row),
        ),
      ],
    );
  }

  Widget _name(AppLocalizations l, StudentResultRow row) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _nameOf(l, row),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
          ),
          if (row.level != null || !row.assigned)
            Text(
              [
                if (row.level != null) row.level!,
                if (!row.assigned) l.exResultsUnassigned,
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
        ],
      );

  Widget _card(BuildContext context, StudentResultRow row) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: row.attempts.isEmpty ? null : () => onOpen(row),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _name(l, row)),
              const SizedBox(width: 8),
              _StatusLabel(row.status),
            ],
          ),
          if (row.dueDate != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l.exerciseCardDue(AppDates.day(row.dueDate!)),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          if (row.attempts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.exResultsFirstTry,
                    style: TextStyle(color: AppColors.textSecondary)),
                _scoreOf(context, row.first),
                if (row.best != null && row.attempts.length > 1) ...[
                  Text(l.exResultsBest,
                      style: TextStyle(color: AppColors.textSecondary)),
                  ScoreBadge(score: row.best!),
                ],
                Text(l.exerciseCardAttempts(row.attempts.length),
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The attempts of one student, newest first.
class _AttemptsSheet extends StatelessWidget {
  const _AttemptsSheet({required this.row});
  final StudentResultRow row;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text(
              l.exResultsAttempts(_nameOf(l, row)),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (i, r) in row.attempts.indexed.toList().reversed)
                  ListTile(
                    title: Text(l.resultAttemptNo(i + 1)),
                    subtitle: Text([
                      if (r.submittedAt != null)
                        AppDates.dayTime(r.submittedAt!),
                      if (r.late) l.resultLate,
                    ].join(' · ')),
                    trailing: _scoreOf(context, r),
                    onTap: () => Navigator.pop(context, r),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _QuestionsTab extends StatelessWidget {
  const _QuestionsTab({required this.rows, required this.onOpenSheet});

  final List<QuestionResultRow> rows;
  final ValueChanged<String> onOpenSheet;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.help_outline,
        title: l.exResultsNoQuestions,
        subtitle: l.exResultsNoQuestionsHint,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      itemCount: rows.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) => i == 0
          ? Text(l.exResultsQuestionsIntro,
              style: TextStyle(color: AppColors.textSecondary))
          : _QuestionTile(row: rows[i - 1], onOpenSheet: onOpenSheet),
    );
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({required this.row, required this.onOpenSheet});

  final QuestionResultRow row;
  final ValueChanged<String> onOpenSheet;

  /// The question itself: a reading group's text comes before it
  /// (`text\n\nquestion`), and here only the question tells them apart.
  static String _promptOf(String text) {
    final cut = text.trimRight().lastIndexOf('\n\n');
    final question = cut < 0 ? '' : text.substring(cut).trim();
    return question.isEmpty ? text.trim() : question;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final item = row.question.item;
    final sheet = item.sheetKey;
    final number = row.question.number;
    final small = TextStyle(fontSize: 13, color: AppColors.textSecondary);
    final percent = row.percent;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (number != null || sheet != null)
                  Text(
                    [
                      if (number != null) l.exResultsQuestionNo(number),
                      if (sheet != null) sheet,
                    ].join(' · '),
                    style: small,
                  ),
                const SizedBox(height: 2),
                Text(
                  _promptOf(item.displayText),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.question
                      .copyWith(fontSize: 16, color: AppColors.textPrimary),
                ),
                if (!row.byMarks)
                  Text(QuestionBankText.answerLine(l, item), style: small),
                const SizedBox(height: 6),
                Text(
                  [
                    if (row.students > 0)
                      row.byMarks
                          ? l.exResultsMarkedAverage(row.students)
                          : l.exResultsRightOf(row.right, row.students),
                    if (row.waiting > 0) l.exResultsWaitingCount(row.waiting),
                  ].join(' · '),
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.navy),
                ),
                if (sheet != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => onOpenSheet(sheet),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36)),
                      child: Text(l.packageProblemOpenSheet),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (percent == null)
            Icon(Icons.hourglass_top, size: 20, color: AppColors.chipAmberFg)
          else
            ScoreBadge(score: percent),
        ],
      ),
    );
  }
}
