import '../../../models/exercise_review.dart';
import '../../../services/exercise_play_service.dart';

/// The listening part of one worksheet in a review: its recording ('' when
/// each question has its own clip) and its script ('' when none was saved).
class ReviewRecording {
  const ReviewRecording({required this.audioUrl, required this.script});

  final String audioUrl;
  final String script;
}

/// Which listening part each question of a review belongs to.
abstract final class ReviewRecordings {
  /// A part starts at the first question with a new recording, or where the
  /// server puts a worksheet's script (its first listening question). The
  /// questions after it with the same recording, or listening questions with
  /// no part recording, belong to it. Null = not a listening part.
  static List<ReviewRecording?> of(
    List<PlayQuestion> questions,
    List<ReviewTranscript> transcripts,
  ) {
    final out = List<ReviewRecording?>.filled(questions.length, null);
    final byQuestion = {for (final t in transcripts) t.questionId: t.text};
    final byAudio = {
      for (final t in transcripts)
        if (t.audioUrl.isNotEmpty) t.audioUrl: t.text,
    };
    final parts = <String, ReviewRecording>{};
    ReviewRecording? current;
    for (final (i, q) in questions.indexed) {
      final url = q.sectionAudioUrl;
      if (url.isNotEmpty) {
        current = parts[url] ??= ReviewRecording(
          audioUrl: url,
          script: byAudio[url] ?? byQuestion[q.id] ?? '',
        );
      } else if (byQuestion[q.id] case final script?) {
        current = ReviewRecording(audioUrl: '', script: script);
      } else if (q.skill != 'listening' || current?.audioUrl.isNotEmpty == true) {
        current = null;
      }
      out[i] = current;
    }
    return out;
  }
}
