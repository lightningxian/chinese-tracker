import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/class_history_section.dart';
import '../../core/widgets/page_switch.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import 'student_sessions_section.dart';

/// Review 2026-12-14: **Classes** holds everything about classes in one
/// place: booking (today and tomorrow), and the vouchers with every class
/// visited. Students and parents used to find these under "History" and
/// "Calendar".
class ClassesTab extends StatefulWidget {
  const ClassesTab({super.key, required this.student, this.forChild = false});

  final AppUser student;

  /// Opened by the linked parent, who books for the child.
  final bool forChild;

  @override
  State<ClassesTab> createState() => _ClassesTabState();
}

class _ClassesTabState extends State<ClassesTab> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.student;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageSwitch(
          labels: {0: l.classesBook, 1: l.classesHistory},
          selected: _page,
          onChanged: (v) => setState(() => _page = v),
        ),
        Expanded(
          child: _page == 0
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    StudentSessionsSection(
                      studentId: s.uid,
                      forStudentId: widget.forChild ? s.uid : null,
                    ),
                  ],
                )
              : PagedClassHistory(
                  studentId: s.uid,
                  onOpenSession: widget.forChild
                      ? null
                      : (r) => context.push('/student/class/${r.sessionId}'),
                ),
        ),
      ],
    );
  }
}
