import 'package:cloud_firestore/cloud_firestore.dart';

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.unit,
    required this.order,
    required this.content,
    required this.teacherId,
    this.audioUrl,
    this.level,
    this.termNumber = 1,
  });

  final String id;
  final String title;
  final String unit;
  final int order;
  final String content;
  final String teacherId;
  final String? audioUrl;
  final String? level;
  final int termNumber;

  String get termLabel => 'Term $termNumber';

  factory Lesson.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Lesson(
      id: doc.id,
      title: data['title'] as String? ?? '',
      // Review 2026-12-09: older or hand-made docs store the unit as a
      // number; one such doc used to break the whole lesson list.
      unit: data['unit']?.toString() ?? 'General',
      order: (data['order'] as num?)?.toInt() ?? 0,
      content: data['content'] as String? ?? '',
      teacherId: data['teacherId'] as String? ?? '',
      audioUrl: data['audioUrl'] as String?,
      level: data['level'] as String?,
      termNumber: (data['termNumber'] as num?)?.toInt() ?? 1,
    );
  }
}
