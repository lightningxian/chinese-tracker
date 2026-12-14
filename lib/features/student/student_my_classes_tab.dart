import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../timetable/classes_tab.dart';

/// The student's **Classes**: book a class, or look at the vouchers and
/// every class visited (review 2026-12-14; it was two places before).
class StudentMyClassesTab extends StatelessWidget {
  const StudentMyClassesTab({super.key, required this.student});

  final AppUser student;

  @override
  Widget build(BuildContext context) => ClassesTab(student: student);
}
