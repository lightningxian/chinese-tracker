import 'package:flutter/foundation.dart';

/// Preview (owner 2026-12-22): an admin looks at the app as a student, a
/// teacher or a parent (2026-12-23). This is what the pages and the bar read; it sits above the
/// session tree, so it outlives the switch.
abstract class PreviewSession extends ChangeNotifier {
  /// The preview on screen; null in the admin's own app.
  PreviewInfo? get current;

  /// True from the tap on Open or Back until the other app is on screen.
  bool get busy;

  /// Opens a preview: one of the admin's own accounts ([accountId], with
  /// [level] for the sample student) or a real person ([viewUid]).
  /// [returnTo] is the admin page to come back to. Throws, with the admin's
  /// page still on screen, when it cannot be opened.
  Future<void> open({
    String? accountId,
    String? viewUid,
    String? level,
    Map<String, String> childLevels = const {},
    required String returnTo,
  });

  /// Back to the admin's app. Never throws.
  Future<void> close();

  /// Why the last preview closed by itself; the admin page shows it once,
  /// so reading it clears it.
  PreviewEnd? takeEnd();
}

enum PreviewKind {
  student,
  teacher,
  parent;

  /// The kind of a preview account's stored role; null for every other role.
  static PreviewKind? fromRole(Object? role) => switch (role) {
        'preview_student' => student,
        'preview_teacher' => teacher,
        'preview_parent' => parent,
        _ => null,
      };

  /// The app's own role that the preview shows ('student', 'teacher', 'parent').
  String get role => name;
}

enum PreviewEnd {
  /// The time was up, or the account was removed (`previewEnded`).
  ended,

  /// Opened again in another tab or device (`previewOpenedElsewhere`).
  openedElsewhere,
}

@immutable
class PreviewInfo {
  const PreviewInfo({
    required this.kind,
    required this.name,
    this.level = '',
    this.viewUid = '',
    required this.expiresAt,
  });

  final PreviewKind kind;

  /// Who is on screen, for the bar.
  final String name;

  /// 'HSK 3'; empty for a teacher or a parent.
  final String level;

  /// The real person looked at; empty for the admin's own sample account.
  final String viewUid;
  final DateTime expiresAt;

  bool get isSample => viewUid.isEmpty;

  /// 'Admin Student (HSK 3)'.
  String get label => level.isEmpty ? name : '$name ($level)';
}
