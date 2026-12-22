import 'package:flutter/foundation.dart';

import '../../core/refresh/app_refresh.dart';
import '../../models/exercise_review.dart';
import '../../services/exercise_play_service.dart';

/// Where the review page gets an attempt from (a fake in tests).
abstract class ExerciseReviewSource {
  Future<ExerciseReviewData> review(String resultId);
}

class ServerExerciseReviewSource implements ExerciseReviewSource {
  ServerExerciseReviewSource([ExercisePlayService? service])
      : _service = service ?? ExercisePlayService();

  final ExercisePlayService _service;

  @override
  Future<ExerciseReviewData> review(String resultId) => _service.getReview(resultId);
}

/// One saved attempt opened again (owner 2026-12-22): loading, failed with
/// Try again, or the review.
class ExerciseReviewViewModel extends ChangeNotifier {
  ExerciseReviewViewModel({
    required this.resultId,
    required ExerciseReviewSource source,
  }) : _source = source {
    AppRefresh.tick.addListener(load);
  }

  final String resultId;
  final ExerciseReviewSource _source;

  ExerciseReviewData? data;

  /// Why the last try failed; null while loading and after a success.
  Object? error;
  int _run = 0;
  bool _disposed = false;

  Future<void> load() async {
    final run = ++_run;
    error = null;
    if (data == null) notifyListeners();
    try {
      final next = await _source.review(resultId);
      if (_disposed || run != _run) return;
      data = next;
    } catch (e) {
      if (_disposed || run != _run) return;
      data = null;
      error = e;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    AppRefresh.tick.removeListener(load);
    super.dispose();
  }
}
