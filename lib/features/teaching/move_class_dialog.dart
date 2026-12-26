import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/utils/shell_tabs.dart' show CloseOnAddressChange;
import '../../core/widgets/discard_guard.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/class_session.dart';
import '../../services/class_service.dart';
import '../../services/firestore_service.dart';
import '../../services/rooms_service.dart';
import '../../services/timetable_service.dart' show clockOf;
import 'class_words.dart';
import 'move_class_view_model.dart';

/// Whether an admin can still move [s]: it has not started, is not closed
/// and not cancelled. A class without a teacher can be moved to one.
bool canMoveClass(ClassSession s) => !s.hasStarted && !s.isClosedOrCancelled;

/// 2026-12-25: moves one class (from the timetable or not) to another day,
/// time, room or teacher. The booked students come along; whoever cannot is
/// named first.
Future<void> showMoveClassDialog(BuildContext context, ClassSession session) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final firestore = context.read<FirestoreService>();
  final done = await showDialog<MoveResult>(
    context: context,
    builder: (_) => CloseOnAddressChange(
      child: MoveClassDialog(
        session: session,
        data: ClassService(),
        teachers: firestore.watchAllTeachers(),
        rooms: RoomsService().watchRooms(),
      ),
    ),
  );
  if (done == null) return;
  messenger.showSnackBar(SnackBar(
    content: Text(done.removed == 0
        ? l.moveClassDone(done.moved)
        : l.moveClassDoneRemoved(done.moved, done.removed)),
  ));
}

class MoveClassDialog extends StatefulWidget {
  const MoveClassDialog({
    super.key,
    required this.session,
    required this.data,
    required this.teachers,
    required this.rooms,
  });

  final ClassSession session;
  final ClassEditData data;
  final Stream<List<AppUser>> teachers;
  final Stream<List<String>> rooms;

  @override
  State<MoveClassDialog> createState() => _MoveClassDialogState();
}

class _MoveClassDialogState extends State<MoveClassDialog> {
  late final _vm = MoveClassViewModel(widget.session, data: widget.data);

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final now = DateTime.tryParse(_vm.date) ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: now.isBefore(today) ? today : now,
      firstDate: today,
      lastDate: today.add(const Duration(days: 366)),
    );
    if (picked != null) _vm.setDate(FirestoreService.sessionDateKey(picked));
  }

  Future<void> _pickTime(int minutes, ValueChanged<int> set) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked != null) set(FirestoreService.minutesOfDay(picked));
  }

  Future<void> _move({bool anyway = false}) async {
    final navigator = Navigator.of(context);
    final r = await _vm.move(anyway: anyway);
    if (r != null && mounted) navigator.pop(r);
  }

  Widget _box(String label, String value, IconData icon, VoidCallback onTap) =>
      InkWell(
        onTap: _vm.saving ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: Icon(icon, size: 18)),
          child: Text(value),
        ),
      );

  @override
  Widget build(BuildContext context) => DiscardGuard(
        isDirty: () => _vm.dirty,
        child: ListenableBuilder(listenable: _vm, builder: (context, _) => _dialog(context)),
      );

  Widget _dialog(BuildContext context) {
    final l = context.l10n;
    final vm = _vm;
    final d = DateTime.tryParse(vm.date);
    final mustConfirm = vm.mustConfirm;
    final indonesian = Localizations.localeOf(context).languageCode == 'id';
    return AlertDialog(
      title: Text(l.moveClassTitle),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.session.sessionTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(l.moveClassHint,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              _box(l.teacherSessionDate, d == null ? vm.date : AppDates.dayWithWeekday(d),
                  Icons.calendar_today_outlined, _pickDate),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _box(l.teacherSessionStart, clockOf(vm.start), Icons.schedule,
                        () => _pickTime(vm.start, vm.setStart)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _box(l.teacherSessionEnd, clockOf(vm.end), Icons.schedule,
                        () => _pickTime(vm.end, vm.setEnd)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<String>>(
                stream: widget.rooms,
                builder: (context, snap) {
                  final rooms = RoomsService.choices(
                      snap.data ?? RoomsService.defaults, widget.session.room);
                  return DropdownButtonFormField<String>(
                    key: ValueKey('room_${rooms.join('|')}'),
                    initialValue: rooms.contains(vm.room) ? vm.room : null,
                    decoration: InputDecoration(labelText: l.roomsLabel),
                    items: [
                      for (final r in rooms) DropdownMenuItem(value: r, child: Text(r)),
                    ],
                    onChanged: vm.saving ? null : (v) => vm.setRoom(v ?? ''),
                  );
                },
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<AppUser>>(
                stream: widget.teachers,
                builder: (context, snap) {
                  final names = {
                    for (final t in snap.data ?? const <AppUser>[])
                      if (t.active || t.uid == vm.teacherId) t.uid: t.staffLabel,
                  };
                  if (vm.teacherId.isNotEmpty && !names.containsKey(vm.teacherId)) {
                    final stored = widget.session.teacherName;
                    names[vm.teacherId] = stored.isEmpty ? '—' : stored;
                  }
                  return DropdownButtonFormField<String>(
                    key: ValueKey('teacher_${names.length}'),
                    initialValue: vm.teacherId.isEmpty ? null : vm.teacherId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.approvalTeacher),
                    items: [
                      for (final t in names.entries)
                        DropdownMenuItem(
                            value: t.key,
                            child: Text(t.value, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: vm.saving ? null : (v) => vm.setTeacher(v ?? ''),
                  );
                },
              ),
              if (vm.timeIsWrong) ...[
                const SizedBox(height: 12),
                Text(l.teacherSessionEndAfterStart, style: TextStyle(color: AppColors.error)),
              ],
              if (vm.conflicts.isNotEmpty) ...[
                const SizedBox(height: 12),
                ShowWhenItAppears(
                  about: vm.saving,
                  child: ConflictList(reasons: vm.conflicts),
                ),
              ],
              if (vm.error != null) ...[
                const SizedBox(height: 12),
                Text(friendlyError(vm.error), style: TextStyle(color: AppColors.error)),
              ],
              if (vm.helpersCannot.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(l.moveClassHelpersCannot,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                for (final h in vm.helpersCannot)
                  Text('• ${h.why.words(indonesian: indonesian)}'),
                const SizedBox(height: 6),
                ShowWhenItAppears(
                  about: vm.saving,
                  child: Text(l.moveClassHelpersHint,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ),
              ],
              if (vm.cannotCome.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(l.moveClassCannotCome(vm.cannotCome.length),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                for (final s in vm.cannotCome)
                  Text('• ${s.name}: ${switch (s.reason) {
                    'expired' => l.moveClassReasonExpired,
                    _ => l.moveClassReasonOverlap,
                  }}'),
                const SizedBox(height: 6),
                ShowWhenItAppears(
                  about: vm.saving,
                  child: Text(l.moveClassAnywayHint,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.maybePop(context), child: Text(l.commonCancel)),
        FilledButton(
          onPressed: vm.canSave ? () => _move(anyway: mustConfirm) : null,
          child: vm.saving
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(mustConfirm ? l.moveClassAnyway : l.moveClassButton),
        ),
      ],
    );
  }
}
