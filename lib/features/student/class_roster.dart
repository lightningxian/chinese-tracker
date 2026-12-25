import '../../models/app_user.dart';
import '../../models/attendance_record.dart';

/// Who is in a class, as a student or a parent sees it (owner 2026-12-25,
/// privacy): the display names of `class_rosters`, and the full label only
/// for the student's own row, from their own record.
class ClassRoster {
  const ClassRoster({required this.count, this.mine, this.classmates = const []});

  factory ClassRoster.of({
    required List<String>? names,
    required AttendanceRecord? own,
    required int bookedCount,
  }) {
    final inClass = own != null && own.inClass;
    final others = [...?names];
    String? mine;
    if (inClass) {
      final latin = own.studentName ?? '';
      mine = AppUser.staffLabelOf(own.studentNameChinese, latin);
      // The list carries no ids: the own row is the one with the own name.
      others.remove(AppUser.peerLabelOf(own.studentNameChinese, latin));
    }
    return ClassRoster(
      // The list is written a moment after a booking, and a class from
      // before the lists has none.
      count: names?.length ?? (inClass && bookedCount == 0 ? 1 : bookedCount),
      mine: mine,
      classmates: others,
    );
  }

  final int count;

  /// The student's own label; null when they are not in the class.
  final String? mine;
  final List<String> classmates;
}
