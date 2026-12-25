import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../models/class_session.dart';
import '../../services/firestore_service.dart';
import 'teacher_session_form_screen.dart';

/// Edit one class by its address (`/teacher|admin/session/:id/edit`). The
/// class is read here, so the page also opens after a refresh.
class ClassEditPage extends StatefulWidget {
  const ClassEditPage({
    super.key,
    required this.sessionId,
    required this.ownUid,
    this.isAdmin = false,
    this.session,
  });

  final String sessionId;
  final String ownUid;
  final bool isAdmin;

  /// Given when the class page opened this one.
  final ClassSession? session;

  @override
  State<ClassEditPage> createState() => _ClassEditPageState();
}

class _ClassEditPageState extends State<ClassEditPage> {
  late final Future<ClassSession?> _session = widget.session != null
      ? Future.value(widget.session)
      : context.read<FirestoreService>().getClassSession(widget.sessionId);

  @override
  Widget build(BuildContext context) => FutureBuilder<ClassSession?>(
        future: _session,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snap.data;
          if (session == null) {
            return Center(
              child: Text(
                snap.hasError
                    ? friendlyError(snap.error)
                    : context.l10n.studentClassNotFound,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }
          return TeacherSessionFormScreen(
            teacherId: widget.ownUid,
            isAdmin: widget.isAdmin,
            session: session,
            embedded: true,
          );
        },
      );
}
