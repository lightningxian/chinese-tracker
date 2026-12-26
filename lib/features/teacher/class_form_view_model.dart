import 'package:flutter/foundation.dart';

import '../../models/class_session.dart';
import '../../services/class_service.dart';

/// Saving the form of one class (a one-off or replacement class). The form
/// keeps its fields; this sends them and holds the server's answer.
class ClassFormViewModel extends ChangeNotifier {
  ClassFormViewModel({
    required ClassEditData data,
    required this.isAdmin,
    required this.ownUid,
    this.existing,
  })  : _data = data,
        teacherId = existing?.teacherId ?? (isAdmin ? '' : ownUid),
        level = existing?.level ?? '',
        // An old class was never on the booking list; a new one is.
        bookable = existing == null || (existing.generated && existing.isOpen);

  final ClassEditData _data;
  final bool isAdmin;
  final String ownUid;
  final ClassSession? existing;
  bool _disposed = false;

  /// Admin: the teacher picked. A teacher's own class is always theirs.
  String teacherId;
  String level;

  /// Students find the class on their booking list.
  bool bookable;

  bool saving = false;
  List<ConflictReason> conflicts = const [];
  Object? error;

  void setTeacher(String v) => _change(() => teacherId = v);
  void setLevel(String v) => _change(() => level = v);
  void setBookable(bool v) => _change(() => bookable = v);

  /// Another date, time or room: the old answer no longer counts.
  void touched() => _change(() {});

  void _change(VoidCallback change) {
    change();
    conflicts = const [];
    error = null;
    _notify();
  }

  /// Only booked students or helper teachers stand in the way: they cannot
  /// come along to the new time. Saving again with `anyway` takes them off.
  bool get canSaveAnyway =>
      conflicts.isNotEmpty &&
      conflicts.every((r) => r.code == 'students' || r.code == 'helpers');

  bool get studentsInTheWay => conflicts.any((r) => r.code == 'students');
  bool get helpersInTheWay => conflicts.any((r) => r.code == 'helpers');

  /// Saves the class; the server's warnings, or null when it was not saved
  /// (see [conflicts] and [error]).
  Future<List<ConflictReason>?> save({
    required String title,
    required String date,
    required int startMinutes,
    required int endMinutes,
    required int capacity,
    required String room,
    bool anyway = false,
  }) async {
    if (saving) return null;
    saving = true;
    conflicts = const [];
    error = null;
    _notify();
    try {
      return await _data.saveClass({
        if (existing != null) 'sessionId': existing!.id,
        'title': title.trim(),
        'date': date,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
        'room': room.trim(),
        'capacity': capacity,
        'level': level,
        'teacherId': isAdmin ? teacherId : ownUid,
        'bookable': bookable,
        if (bookable) 'isOpen': true,
        if (anyway) 'confirm': true,
        // Not on the form: a value the class already has is kept.
        if (existing?.mode != null) 'mode': existing!.mode!.value,
      });
    } on ClassConflictException catch (e) {
      conflicts = e.reasons;
    } catch (e) {
      error = e;
    } finally {
      saving = false;
      _notify();
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
