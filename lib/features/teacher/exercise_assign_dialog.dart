import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/exercise_authoring_platform.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/exercise.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import 'exercise_assign_view_model.dart';
import 'package_problems.dart';

/// Pick the students who may do [exercise]. Students already assigned come
/// pre-ticked with their due date; unticking one removes the assignment.
/// Only assigned students see the exercise. True = something was saved, so a
/// list behind the window should be read again.
Future<bool> showExerciseAssignDialog(
  BuildContext context, {
  required Exercise exercise,
}) async {
  final user = context.read<AuthService>().appUser!;
  final teacherId = AppConstants.contentTeacherId(user);
  final source = FirebaseExerciseAssignSource(
    context.read<FirestoreService>(),
    teacherId: teacherId,
  );
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => ExerciseAssignDialog(
      exercise: exercise,
      source: source,
      ownerId: teacherId,
      canPublish: ExerciseAuthoringPlatform.canEditExercise(user, exercise),
    ),
  );
  return saved ?? false;
}

class ExerciseAssignDialog extends StatefulWidget {
  const ExerciseAssignDialog({
    super.key,
    required this.exercise,
    required this.source,
    required this.ownerId,
    required this.canPublish,
  });

  final Exercise exercise;
  final ExerciseAssignSource source;

  /// Whose bank the worksheets are in, for opening one from here.
  final String ownerId;

  /// Whether this user may publish the exercise when it is a draft.
  final bool canPublish;

  @override
  State<ExerciseAssignDialog> createState() => _ExerciseAssignDialogState();
}

class _ExerciseAssignDialogState extends State<ExerciseAssignDialog> {
  late final _vm = ExerciseAssignViewModel(
      exercise: widget.exercise, source: widget.source);

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  static String _message(AppLocalizations l, AssignOutcome o) {
    if (o.nothingChanged) return l.assignOutcomeNothing;
    final what = [
      if (o.published) l.assignOutcomePublished,
      if (o.added > 0) l.assignOutcomeAdded(o.added),
      if (o.datesChanged > 0) l.assignOutcomeDates(o.datesChanged),
      if (o.removed > 0) l.assignOutcomeRemoved(o.removed),
    ].join(', ');
    return o.stillDraft ? '$what. ${l.assignOutcomeStillDraft}' : '$what.';
  }

  Future<void> _save({bool publish = false}) async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final outcome = await _vm.save(publish: publish);
      // Refused: the reasons show in the window.
      if (outcome == null || !mounted) return;
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(_message(l, outcome))));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l.assignCouldNot(friendlyError(e)))));
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _vm.dueDate;
    final picked = await showDatePicker(
      context: context,
      // A date that has passed cannot be picked again.
      initialDate: current == null
          ? today.add(const Duration(days: 7))
          : current.isBefore(today)
              ? today
              : current,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 2)),
    );
    if (picked != null && mounted) _vm.setDueDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // One scroll for everything above the buttons: on a phone with
              // the keyboard open the head alone can fill the window.
              Flexible(
                child: CustomScrollView(
                  shrinkWrap: true,
                  slivers: [
                    SliverToBoxAdapter(child: _head(context)),
                    ..._students(context),
                  ],
                ),
              ),
              const Divider(height: 1),
              _buttons(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final l = context.l10n;
    final shown = _vm.visible.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.assignTitle(widget.exercise.title),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l.assignOnlyTicked,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          if (_vm.problems.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Note(
              icon: Icons.warning_amber_rounded,
              title: l.packageProblemTitle,
              text: l.packageProblemBody,
              child: PackageProblemsList(
                problems: _vm.problems,
                ownerId: widget.ownerId,
                onReturn: _vm.checkPackage,
              ),
            ),
          ],
          if (!widget.exercise.isPublished) ...[
            const SizedBox(height: 12),
            _Note(
              icon: Icons.visibility_off_outlined,
              text: l.assignDraftNote,
            ),
          ],
          const SizedBox(height: 12),
          _dueRow(context),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: l.assignSearchStudents,
                    isDense: true,
                  ),
                  onChanged: _vm.setSearch,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 130,
                child: DropdownButtonFormField<String?>(
                  initialValue: _vm.levelFilter,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l.bankFiltersLevel,
                    isDense: true,
                  ),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l.bankFiltersAll)),
                    for (final level in {
                      ...AppConstants.hskLevels,
                      if (_vm.levelFilter != null) _vm.levelFilter!,
                    })
                      DropdownMenuItem(value: level, child: Text(level)),
                  ],
                  onChanged: _vm.setLevel,
                ),
              ),
            ],
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: shown == 0 ? null : _vm.selectAllShown,
                child: Text(l.assignSelectAllShown(shown)),
              ),
              TextButton(
                onPressed: _vm.selected.isEmpty ? null : _vm.clearSelection,
                child: Text(l.assignClear),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The due date of everyone ticked, with what choosing one will change.
  Widget _dueRow(BuildContext context) {
    final l = context.l10n;
    final due = _vm.dueDate;
    final changed = _vm.dateChanged.length;
    final hint = _vm.differentDates
        ? l.assignDifferentDatesHint
        : changed > 0
            ? l.assignDateChangeHint(changed)
            : _vm.presentDatePassed && _vm.added.isNotEmpty
                ? l.assignPastDateHint
                : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(l.assignDueLabel,
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(width: 10),
            Flexible(
              child: Tooltip(
                message: l.assignChooseDate,
                child: OutlinedButton.icon(
                  onPressed: _vm.loading ? null : _pickDate,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    _vm.loading
                        ? '…'
                        : _vm.differentDates
                            ? l.assignDifferentDates
                            : due == null
                                ? l.assignNoDueDate
                                : AppDates.dayWithWeekday(due),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            if (due != null || _vm.differentDates)
              IconButton(
                onPressed: () => _vm.setDueDate(null),
                icon: const Icon(Icons.close, size: 18),
                tooltip: l.assignClearDate,
              ),
          ],
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
      ],
    );
  }

  List<Widget> _students(BuildContext context) {
    final l = context.l10n;
    if (_vm.loadError != null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(friendlyError(_vm.loadError),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.error)),
          ),
        ),
      ];
    }
    if (_vm.loading) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    final students = _vm.visible;
    if (students.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.people_outline,
            title: l.assignNoStudentsTitle,
            subtitle: l.assignNoStudentsSubtitle,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: students.length,
        itemBuilder: (context, i) => _studentRow(l, students[i]),
      ),
    ];
  }

  Widget _studentRow(AppLocalizations l, AppUser s) {
    final assignment = _vm.assignmentOf(s.uid);
    final due = assignment?.dueDate;
    return CheckboxListTile(
      value: _vm.selected.contains(s.uid),
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(s.staffLabel),
      subtitle: Text(
        [
          if (s.level != null) s.level!,
          if (assignment != null) ...[
            l.assignAlreadyAssigned,
            due == null ? l.assignRowNoDue : l.assignRowDue(AppDates.day(due)),
            if (assignment.done == true) l.assignFinished,
          ],
        ].join(' · '),
      ),
      onChanged: _vm.saving ? null : (v) => _vm.toggle(s.uid, v == true),
    );
  }

  Widget _buttons(BuildContext context) {
    final l = context.l10n;
    final saving = _vm.saving;
    final blocked = saving || _vm.loading || _vm.loadError != null;
    final draft = !widget.exercise.isPublished;
    final publishes = draft && widget.canPublish;
    final label =
        saving ? l.assignSaving : l.assignSaveCount(_vm.selected.length);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          if (publishes)
            OutlinedButton(
              onPressed: blocked ? null : _save,
              child: Text(l.assignKeepDraft),
            ),
          FilledButton.icon(
            onPressed: blocked ? null : () => _save(publish: publishes),
            style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
            icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
            label: Text(publishes && !saving ? l.assignPublishAndAssign : label),
          ),
        ],
      ),
    );
  }
}

/// An amber note above the list.
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.title, this.child});

  final IconData icon;
  final String text;
  final String? title;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.chipAmberBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.chipAmberFg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(title!,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: AppColors.navy)),
                  Text(text),
                  if (child != null) child!,
                ],
              ),
            ),
          ],
        ),
      );
}
