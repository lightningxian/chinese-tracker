import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationKind {
  registration('registration'),
  session('session'),
  grading('grading'),

  /// "Due today" reminders written by the `dailyReminders` function.
  reminder('reminder'),

  /// Level promotions (Build 2B): "Promotion to check" for admins, "Level
  /// up" for the student and a linked parent.
  promotion('promotion'),

  /// Progress warnings (Build 4), sent by the daily job.
  progress('progress'),

  /// New homework, or a teacher's reminder of it (2026-12-22).
  homework('homework'),

  /// Owner 2026-11-23/24: a closed day or an admin's News post.
  announcement('announcement'),

  /// Error alerts (2026-12-10): a background job failed or the daily
  /// health check found a problem (admins only).
  system('system');

  const NotificationKind(this.value);

  final String value;

  static NotificationKind fromValue(String? value) {
    return NotificationKind.values.firstWhere(
      (k) => k.value == value,
      orElse: () => NotificationKind.session,
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.titleId = '',
    this.bodyId = '',
    required this.forRole,
    this.userId,
    this.read = false,
    this.createdAt,
    this.targetRoute,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;

  /// The Indonesian text the functions write beside the English one
  /// (2026-12-25); empty on older notices and on News, which stays as typed.
  final String titleId;
  final String bodyId;

  String titleIn({required bool indonesian}) =>
      indonesian && titleId.isNotEmpty ? titleId : title;
  String bodyIn({required bool indonesian}) =>
      indonesian && bodyId.isNotEmpty ? bodyId : body;

  /// `admin`, `teacher`, `student`, or `all`
  final String forRole;
  final String? userId;
  final bool read;
  final DateTime? createdAt;
  final String? targetRoute;

  factory AppNotification.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      kind: NotificationKind.fromValue(data['kind'] as String?),
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      titleId: data['titleId'] as String? ?? '',
      bodyId: data['bodyId'] as String? ?? '',
      forRole: data['forRole'] as String? ?? 'all',
      userId: data['userId'] as String?,
      read: data['read'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      targetRoute: data['targetRoute'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'kind': kind.value,
        'title': title,
        'body': body,
        'forRole': forRole,
        // Broadcasts store '' (not a missing field) so clients can query them.
        'userId': userId ?? '',
        'read': read,
        'createdAt': FieldValue.serverTimestamp(),
        if (targetRoute != null && targetRoute!.isNotEmpty)
          'targetRoute': targetRoute,
      };
}
