import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/class_session.dart';
import '../../services/class_service.dart';
import '../../services/rooms_service.dart';
import '../../services/firestore_service.dart';
import '../teaching/class_words.dart';
import 'class_form_view_model.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/utils/load_errors.dart';

/// One class that is not from the timetable: an extra or a replacement class.
/// A teacher makes their own; an admin ([isAdmin]) picks the teacher. Both
/// are saved by the `saveClass` function.
class TeacherSessionFormScreen extends StatefulWidget {
  const TeacherSessionFormScreen({
    super.key,
    required this.teacherId,
    this.isAdmin = false,
    this.session,
    this.embedded = false,
    this.initialDate,
    this.data,
    this.rooms,
  });

  /// For tests.
  final ClassEditData? data;
  final Stream<List<String>>? rooms;

  /// The signed-in person: the teacher of a new class, unless [isAdmin].
  final String teacherId;
  final bool isAdmin;
  final ClassSession? session;
  final bool embedded;

  /// Pre-selects the date when opened from the calendar (`?date=yyyy-MM-dd`).
  final DateTime? initialDate;

  bool get isEditing => session != null;

  @override
  State<TeacherSessionFormScreen> createState() =>
      _TeacherSessionFormScreenState();
}

class _TeacherSessionFormScreenState extends State<TeacherSessionFormScreen> {
  static const _durationPresets = [60, 90, 120];

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _capacityController = TextEditingController();
  final _roomController = TextEditingController();
  late final _rooms = widget.rooms ?? RoomsService().watchRooms();
  late DateTime _selectedDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late final Stream<List<AppUser>>? _teachers = widget.isAdmin
      ? context.read<FirestoreService>().watchAllTeachers()
      : null;
  late final ClassFormViewModel _vm = ClassFormViewModel(
    data: widget.data ?? ClassService(),
    isAdmin: widget.isAdmin,
    ownUid: widget.teacherId,
    existing: widget.session,
  )..addListener(_onVm);
  String? _error;

  void _onVm() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final session = widget.session;
    _selectedDate = session != null
        ? DateTime.tryParse(session.sessionDate) ?? DateTime.now()
        : widget.initialDate ?? DateTime.now();
    _titleController.text = session?.sessionTitle ?? '';
    final startMinutes = session?.startMinutes ?? (15 * 60);
    final endMinutes = session?.endMinutes ?? (16 * 60 + 30);
    _startTime = TimeOfDay(hour: startMinutes ~/ 60, minute: startMinutes % 60);
    _endTime = TimeOfDay(hour: endMinutes ~/ 60, minute: endMinutes % 60);
    // Like a new schedule (owner 2026-11-16: 6 to 8 seats).
    _capacityController.text = '${session?.capacity ?? 8}';
    _roomController.text = session?.room ?? '';
  }

  @override
  void dispose() {
    _vm
      ..removeListener(_onVm)
      ..dispose();
    _titleController.dispose();
    _capacityController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    // As the server: at most a year away (an older class keeps its date).
    final today = DateUtils.dateOnly(DateTime.now());
    final first = today.subtract(const Duration(days: 365));
    final last = today.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: _selectedDate.isBefore(first) ? _selectedDate : first,
      lastDate: _selectedDate.isAfter(last) ? _selectedDate : last,
    );
    if (picked == null || !mounted) return;
    _selectedDate = picked;
    _vm.touched();
  }

  Future<void> _pickStartTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _startTime);
    if (picked == null || !mounted) return;
    _startTime = picked;
    _vm.touched();
  }

  Future<void> _pickEndTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _endTime);
    if (picked == null || !mounted) return;
    _endTime = picked;
    _vm.touched();
  }

  void _applyDurationPreset(int minutes) {
    final start = FirestoreService.minutesOfDay(_startTime);
    final endMinutes = start + minutes;
    if (endMinutes >= 24 * 60) return;
    _endTime = TimeOfDay(hour: endMinutes ~/ 60, minute: endMinutes % 60);
    _vm.touched();
  }

  int get _selectedDurationMinutes {
    final diff = FirestoreService.minutesOfDay(_endTime) -
        FirestoreService.minutesOfDay(_startTime);
    return diff > 0 ? diff : 0;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final startMinutes = FirestoreService.minutesOfDay(_startTime);
    final endMinutes = FirestoreService.minutesOfDay(_endTime);
    if (endMinutes <= startMinutes) {
      setState(() => _error = context.l10n.teacherSessionEndAfterStart);
      return;
    }

    setState(() => _error = null);
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final warnings = await _vm.save(
      title: _titleController.text,
      date: FirestoreService.sessionDateKey(_selectedDate),
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      capacity: int.parse(_capacityController.text.trim()),
      room: _roomController.text,
      anyway: _vm.canSaveAnyway,
    );
    if (warnings == null || !mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text([
        l.classSaved,
        for (final w in warnings) w.words(indonesian: l.localeName == 'id'),
      ].join('\n')),
      duration: Duration(seconds: warnings.isEmpty ? 4 : 10),
    ));
    _startSig = _sig(); // Saved: nothing to discard.
    context.pop();
  }

  /// Owner 2026-11-24: what the editor held when it opened (or loaded).
  String? _startSig;
  String _sig() => [_titleController.text, _capacityController.text, _roomController.text, '$_selectedDate', '$_startTime', '$_endTime', _vm.teacherId, _vm.level, '${_vm.bookable}'].join('|');
  bool get _dirty => _startSig != null && _sig() != _startSig;
  bool get _saving => _vm.saving;

  @override
  Widget build(BuildContext context) {
    if (_startSig == null && (true)) _startSig = _sig();
    return DiscardGuard(isDirty: () => !_saving && _dirty, child: _buildEditor(context));
  }

  Widget _buildEditor(BuildContext context) {
    final l = context.l10n;
    final dateLabel = DateFormat('EEE, d MMM yyyy').format(_selectedDate);

    return ShellNestedPage(
      embedded: widget.embedded,
      title: widget.isEditing
          ? l.teacherSessionEditTitle
          : l.teacherShellNewClass,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: l.teacherSessionClassTitle,
                  hintText: l.teacherSessionClassTitleHint,
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? l.teacherSessionClassTitleRequired
                    : null,
              ),
              const SizedBox(height: 16),
              if (_teachers != null) ...[
                StreamBuilder<List<AppUser>>(
                  stream: _teachers,
                  builder: (context, snap) {
                    final names = {
                      for (final t in snap.data ?? const <AppUser>[])
                        if (t.active || t.uid == _vm.teacherId)
                          t.uid: t.staffLabel,
                    };
                    final now = _vm.teacherId;
                    // The class's own teacher stays, also when the account
                    // is no longer in the list.
                    if (now.isNotEmpty && !names.containsKey(now)) {
                      final stored = widget.session?.teacherName ?? '';
                      names[now] = stored.isEmpty ? '—' : stored;
                    }
                    return DropdownButtonFormField<String>(
                      key: ValueKey('teacher_${names.length}'),
                      initialValue: now.isEmpty ? null : now,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l.approvalTeacher,
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      items: [
                        for (final t in names.entries)
                          DropdownMenuItem(
                              value: t.key,
                              child: Text(t.value,
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => _vm.setTeacher(v ?? ''),
                      validator: (v) => v == null || v.isEmpty
                          ? l.classTeacherRequired
                          : null,
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
              AppCard(
                onTap: _pickDate,
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, color: AppColors.teal),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.teacherSessionDate,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            dateLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      onTap: _pickStartTime,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.teacherSessionStart,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            _startTime.format(context),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppCard(
                      onTap: _pickEndTime,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.teacherSessionEnd,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            _endTime.format(context),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l.teacherSessionDuration,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _durationPresets.map((minutes) {
                  final selected = _selectedDurationMinutes == minutes;
                  return ChoiceChip(
                    label: Text(l.teacherSessionMinutes(minutes)),
                    selected: selected,
                    onSelected: (_) => _applyDurationPreset(minutes),
                    selectedColor: AppColors.teal.withValues(alpha: 0.15),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color:
                          selected ? AppColors.teal : AppColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: selected ? AppColors.teal : AppColors.border,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _capacityController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l.teacherSessionCapacity,
                  hintText: l.teacherSessionCapacityHint,
                ),
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || n < 1) return l.teacherSessionCapacityMin;
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Build 3: the room comes from the Org settings list; a stored
              // room that is no longer listed stays selectable. Mode and
              // registration state stay hidden (kept on save untouched).
              StreamBuilder<List<String>>(
                stream: _rooms,
                builder: (context, snap) {
                  final rooms = RoomsService.choices(
                      snap.data ?? RoomsService.defaults,
                      _roomController.text);
                  final current = _roomController.text.trim();
                  return DropdownButtonFormField<String>(
                    key: ValueKey('room_${rooms.join('|')}_$current'),
                    initialValue: rooms.contains(current) ? current : null,
                    decoration: InputDecoration(
                      labelText: l.roomsLabel,
                      prefixIcon: const Icon(Icons.meeting_room_outlined),
                    ),
                    items: [
                      for (final r in rooms)
                        DropdownMenuItem(value: r, child: Text(r)),
                    ],
                    onChanged: (v) {
                      _roomController.text = v ?? '';
                      _vm.touched();
                    },
                    // An old class may have none.
                    validator: (v) => (v == null || v.isEmpty) &&
                            (!widget.isEditing ||
                                (widget.session?.room ?? '').isNotEmpty)
                        ? l.classRoomRequired
                        : null,
                  );
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _vm.level,
                decoration: InputDecoration(
                  labelText: l.commonHskLevel,
                  prefixIcon: const Icon(Icons.school_outlined),
                ),
                items: [
                  DropdownMenuItem(value: '', child: Text(l.bookingAllLevels)),
                  for (final lv in {
                    ...AppConstants.hskLevels,
                    if (_vm.level.isNotEmpty) _vm.level,
                  })
                    DropdownMenuItem(value: lv, child: Text(lv)),
                ],
                onChanged: (v) => _vm.setLevel(v ?? ''),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.classBookable),
                  subtitle: Text(l.classBookableHint),
                  value: _vm.bookable,
                  onChanged: _vm.setBookable,
                ),
              ),
              const SizedBox(height: 24),
              // Next to the button: the page is long on a phone.
              if (_vm.conflicts.isNotEmpty ||
                  _vm.error != null ||
                  _error != null) ...[
                ShowWhenItAppears(
                  about: _saving,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _vm.conflicts.isNotEmpty
                        ? ConflictList(reasons: _vm.conflicts)
                        : Text(
                            _error ?? friendlyError(_vm.error),
                            style: TextStyle(color: AppColors.error),
                          ),
                  ),
                ),
                if (_vm.canSaveAnyway) ...[
                  const SizedBox(height: 8),
                  if (_vm.studentsInTheWay)
                    Text(l.classSaveAnywayHint,
                        style: TextStyle(color: AppColors.textSecondary)),
                  if (_vm.helpersInTheWay)
                    Text(l.classSaveAnywayHelpersHint,
                        style: TextStyle(color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _vm.canSaveAnyway
                            ? l.classSaveAnyway
                            : widget.isEditing
                                ? l.teacherSessionSaveChanges
                                : l.teacherSessionCreate,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
