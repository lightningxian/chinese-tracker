import 'package:flutter/foundation.dart';

import '../../models/class_session.dart';
import '../../services/class_service.dart';

/// The state of the **Move class** dialog: the new date, time, room and
/// teacher, and what the server says about them.
class MoveClassViewModel extends ChangeNotifier {
  MoveClassViewModel(this.session, {required ClassEditData data})
      : _data = data,
        date = session.sessionDate,
        start = session.startMinutes,
        end = session.endMinutes,
        room = (session.room ?? '').trim(),
        teacherId = session.teacherId;

  final ClassSession session;
  final ClassEditData _data;
  bool _disposed = false;

  /// `yyyy-MM-dd`.
  String date;
  int start;
  int end;
  String room;
  String teacherId;

  bool saving = false;

  /// Why the class cannot be at that time.
  List<ConflictReason> conflicts = const [];

  /// Booked students who cannot come along; the admin may move it anyway.
  List<CannotMove> cannotCome = const [];

  /// Helper teachers who cannot come along; the class may move without them.
  List<HelperCannot> helpersCannot = const [];
  Object? error;

  /// The server named somebody who cannot come: **Move anyway**.
  bool get mustConfirm => cannotCome.isNotEmpty || helpersCannot.isNotEmpty;

  bool get dirty =>
      date != session.sessionDate ||
      start != session.startMinutes ||
      end != session.endMinutes ||
      room != (session.room ?? '').trim() ||
      teacherId != session.teacherId;

  bool get timeIsWrong => end <= start;
  /// A class that has no room may be moved without one.
  bool get canSave => !saving && dirty && !timeIsWrong;

  void _change(VoidCallback change) {
    change();
    // The old answer was about the old time.
    conflicts = const [];
    cannotCome = const [];
    helpersCannot = const [];
    error = null;
    _notify();
  }

  void setDate(String v) => _change(() => date = v);

  /// The class keeps its length when it starts at another time.
  void setStart(int v) => _change(() {
        final length = end - start;
        start = v;
        if (length > 0 && v + length < 24 * 60) end = v + length;
      });
  void setEnd(int v) => _change(() => end = v);
  void setRoom(String v) => _change(() => room = v);
  void setTeacher(String v) => _change(() => teacherId = v);

  /// Moves the class; null = not moved (see [conflicts], [cannotCome],
  /// [helpersCannot], [error]). [anyway] takes those people off the class.
  Future<MoveResult?> move({bool anyway = false}) async {
    if (!canSave) return null;
    saving = true;
    conflicts = const [];
    error = null;
    _notify();
    try {
      final r = await _data.moveSession({
        'sessionId': session.id,
        'date': date,
        'startMinutes': start,
        'endMinutes': end,
        'room': room,
        if (teacherId.isNotEmpty) 'teacherId': teacherId,
        'askHelpers': true,
        if (anyway) 'confirm': true,
      });
      if (r.needsConfirm) {
        cannotCome = r.students;
        helpersCannot = r.helpers;
        return null;
      }
      return r;
    } on ClassConflictException catch (e) {
      conflicts = e.reasons;
      cannotCome = const [];
      helpersCannot = const [];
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
