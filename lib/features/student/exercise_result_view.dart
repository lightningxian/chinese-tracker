import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/exercise_utils.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confetti_burst.dart';
import '../../core/widgets/score_summary.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_review.dart';
import '../../services/exercise_play_service.dart';
import '../quiz/quiz_voice.dart';
import 'exercise_play_view_model.dart';
import 'widgets/review_audio.dart';
import 'widgets/review_recordings.dart';
import 'widgets/review_tile.dart';
import 'widgets/story_pages.dart';
import 'widgets/story_view.dart';

/// The result of one attempt with its review: just finished, a mistakes
/// session, or opened again by the student, their parent or staff. A body
/// only: the screen around it owns the app bar. A button whose callback is
/// null is not shown.
class ExerciseResultView extends StatefulWidget {
  const ExerciseResultView({
    super.key,
    required this.data,
    required this.onDone,
    this.onTryAgain,
    this.onPractiseWrong,
    this.timeUp = false,
    this.reopened = false,
    this.staff = false,
    this.saved = true,
    this.voice,
    this.audio,
  });

  final ExerciseReviewData data;
  final VoidCallback onDone;
  final VoidCallback? onTryAgain;

  /// "Practise the N wrong ones" (N = `data.wrongIds.length`). The button
  /// hides itself when there are none and for exams.
  final VoidCallback? onPractiseWrong;

  /// The clock ended the attempt.
  final bool timeUp;

  /// Opened from the history, not just finished: no confetti.
  final bool reopened;

  /// Read by someone else than the student who answered (staff, a parent):
  /// "Answer", not "Your answer", and no advice to the student.
  final bool staff;

  /// False for a try-out in a preview (owner 2026-12-22): nothing went to a
  /// teacher, so only the part marked by the app is shown.
  final bool saved;

  /// For tests; the device's voice and player when null.
  final QuizVoice? voice;
  final ReviewAudio? audio;

  @override
  State<ExerciseResultView> createState() => _ExerciseResultViewState();
}

class _ExerciseResultViewState extends State<ExerciseResultView> {
  /// Only the questions not fully right (owner 2026-12-18).
  bool _wrongOnly = false;

  late final ReviewAudio _audio = widget.audio ?? ReviewAudio();
  late final QuizVoice _voice = widget.voice ?? DeviceQuizVoice.instance;

  /// The device has a Mandarin voice: the words get a speaker.
  bool _canSpeak = false;

  List<PlayQuestion> get _questions => widget.data.questions;

  bool _voiceAsked = false;

  /// Only when a word list is opened: many reviews never need the voice.
  Future<void> _askVoice() async {
    if (_voiceAsked) return;
    _voiceAsked = true;
    final ready = await _voice.ready();
    if (mounted && ready) setState(() => _canSpeak = true);
  }

  @override
  void dispose() {
    if (_canSpeak) _voice.stop();
    _audio.dispose();
    super.dispose();
  }

  /// The next page may open over this one: its sounds stop.
  void _leave(VoidCallback go) {
    _audio.pause();
    if (_canSpeak) _voice.stop();
    go();
  }

  /// Not fully right. Not a question without a key, nor writing that still
  /// waits for the teacher.
  bool _wrong(PlayQuestion q) {
    final c = widget.data.result.review[q.id];
    if (c == null || c.correct || c.noKey) return false;
    return !(c.needsMarking && q.type.isTeacherMarked);
  }

  /// "Sent. Your teacher will mark 2 answers", or null when all is marked.
  String? _waitingTitle(AppLocalizations l) {
    final result = widget.data.result;
    if (!result.isPending) return null;
    if (!widget.saved) return _checked.isEmpty ? l.previewNotSaved : null;
    final open = result.open > 0
        ? result.open
        : result.review.values.where((c) => c.needsMarking).length;
    // An older server does not say how many: at least one.
    final n = open > 0 ? open : 1;
    return widget.staff ? l.reviewWaitingStaff(n) : l.reviewSentWaiting(n);
  }

  /// What the app itself marked.
  Iterable<AnswerCheck> get _checked => widget.saved
      ? widget.data.result.review.values.where((c) => !c.needsMarking && !c.noKey)
      : [
          for (final q in _questions)
            if (!q.type.isTeacherMarked)
              if (widget.data.result.review[q.id] case final c? when !c.noKey) c,
        ];

  /// The score, without the writing that nobody will mark in a preview.
  int get _score {
    final result = widget.data.result;
    if (widget.saved || !result.isPending) return result.score;
    var earned = 0.0;
    var possible = 0.0;
    for (final c in _checked) {
      final max = c.maxPoints ?? 1;
      earned += (c.credit ?? (c.correct ? 1 : 0)) * max;
      possible += max;
    }
    return possible == 0 ? 0 : (earned / possible * 100).round();
  }

  /// While answers wait: how the checked ones went, never "0 of 1 correct".
  String? _countsWhileWaiting(AppLocalizations l) {
    final result = widget.data.result;
    if (!result.isPending) return null;
    final checked = _checked;
    if (checked.isEmpty) return '';
    final right = checked.where((c) => c.correct).length;
    return widget.saved
        ? l.reviewSoFar(right, checked.length)
        : l.scoreSummaryCorrectOf(right, checked.length);
  }

  /// Honest words for the student (owner 2026-12-22: never "you're
  /// improving" at a low score).
  String? _message(AppLocalizations l) {
    final result = widget.data.result;
    if (widget.staff || result.isPending || result.late || result.total == 0) return null;
    return switch (result.score) {
      >= 90 => l.scoreSummaryPassed,
      >= 70 => l.scoreSummaryGood,
      >= 40 => l.scoreSummaryKeepPracticing,
      _ => l.scoreSummaryHard,
    };
  }

  String _subtitle(AppLocalizations l) {
    final data = widget.data;
    final result = data.result;
    final title = data.title.isNotEmpty
        ? data.title
        : result.left != null
            ? l.mistakesTitle
            : l.commonExerciseFallback;
    return [
      [
        if (widget.staff && data.studentName.isNotEmpty) data.studentName,
        if (result.attemptNo != null) l.resultAttemptNo(result.attemptNo!),
        title,
        if (widget.reopened && data.submittedAt != null) AppDates.dayTime(data.submittedAt!),
      ].join(' · '),
      if (result.late)
        l.exercisePlayLateSubtitle
      else if (result.isPending && !widget.staff && widget.saved)
        l.playPendingSubtitle
      else if (widget.timeUp)
        l.exercisePlayTimeUpSubtitle,
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final data = widget.data;
    final result = data.result;
    final answers = data.answers;
    final wrongCount = _questions.where(_wrong).length;
    final shown = [
      for (final (i, q) in _questions.indexed)
        if (!_wrongOnly || _wrong(q)) (i, q),
    ];
    final practise = data.wrongIds.length;
    final canPractise =
        widget.onPractiseWrong != null && practise > 0 && !data.isExam;
    final recordings = ReviewRecordings.of(_questions, result.transcripts);
    final hasSections = _questions.any((q) => q.section.isNotEmpty);
    final stories = StoryPages.of(_questions);
    final summary = ScoreSummary(
      scorePercent: _score,
      correctCount: result.correct,
      totalCount: result.total,
      primaryLabel: l.exercisePlayDone,
      subtitle: _subtitle(l),
      waitingTitle: _waitingTitle(l),
      countsLabel: _countsWhileWaiting(l),
      message: _message(l),
      timeLabel: ExerciseUtils.formatClock(result.durationSeconds),
      onPrimaryPressed: widget.onDone,
      // Owner 2026-12-18: what to do next, above a long review.
      actions: [
        if (canPractise)
          FilledButton.icon(
            onPressed: () => _leave(widget.onPractiseWrong!),
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            icon: const Icon(Icons.fitness_center, size: 18),
            label: Text(l.reviewPractiseWrong(practise)),
          ),
        if (widget.onTryAgain != null)
          OutlinedButton.icon(
            onPressed: () => _leave(widget.onTryAgain!),
            icon: const Icon(Icons.replay, size: 18),
            label: Text(l.exercisePlayTryAgain),
          ),
        FilledButton.icon(
          onPressed: widget.onDone,
          icon: const Icon(Icons.check, size: 18),
          label: Text(l.exercisePlayDone),
        ),
      ],
      // No review when the server did not send one (older function build).
      details: result.review.isEmpty
          ? [..._notes(l), ..._hskMarks(result)]
          : [
              ..._notes(l),
              ..._hskMarks(result),
              // Under each other when a narrow phone has no room.
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowSpacing: 8,
                children: [
                  Text(
                    l.exercisePlayReview,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      fontSize: 16,
                    ),
                  ),
                  if (wrongCount > 0 && wrongCount < _questions.length)
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
                      segments: [
                        ButtonSegment(value: false, label: Text(l.playReviewAll)),
                        ButtonSegment(value: true, label: Text(l.playReviewWrongOnly(wrongCount))),
                      ],
                      selected: {_wrongOnly},
                      onSelectionChanged: (v) => setState(() => _wrongOnly = v.first),
                    ),
                ],
              ),
              for (final (k, (i, question)) in shown.indexed) ...[
                // The section heading where a new section starts.
                if (hasSections &&
                    question.section.isNotEmpty &&
                    (k == 0 || shown[k - 1].$2.section != question.section))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        question.section,
                        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.teal),
                      ),
                    ),
                  ),
                // The recording and its script where a listening part
                // starts, among the questions shown.
                if (recordings[i] != null &&
                    (k == 0 || recordings[shown[k - 1].$1] != recordings[i]))
                  _RecordingCard(recording: recordings[i]!, audio: _audio),
                // A story once, folded, before the first of its questions
                // shown (owner 2026-12-21).
                if (stories[i] != null &&
                    (k == 0 || stories[shown[k - 1].$1] != stories[i]))
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ExpansionTile(
                      leading: Icon(Icons.auto_stories_outlined, color: AppColors.teal),
                      title: Text(l.playStory),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        StoryText(
                          story: stories[i]!.story,
                          blanks: StoryPages.blanks(stories[i]!, _questions, (q) => answers[q.id]),
                          style: AppTextStyles.question.copyWith(height: 1.8),
                        ),
                      ],
                    ),
                  ),
                ReviewTile(
                  key: ValueKey(question.id),
                  number: i + 1,
                  question: stories[i] == null
                      ? question
                      : StoryPages.withoutStory(question, stories[i]!.story, blank: l.playBlank),
                  check: result.review[question.id],
                  given: answers[question.id],
                  audio: _audio,
                  answersSaved: data.answersSaved,
                  others: widget.staff,
                  words: result.words[question.id] ?? const [],
                  voice: _canSpeak ? _voice : null,
                  onWordsOpened: _askVoice,
                ),
              ],
            ],
    );
    if (widget.reopened || result.score < 70 || result.isPending) {
      return summary;
    }
    return Stack(
      children: [
        summary,
        const Positioned.fill(child: ConfettiBurst()),
      ],
    );
  }

  List<Widget> _notes(AppLocalizations l) {
    final data = widget.data;
    final left = data.result.left;
    return [
      if (left != null)
        left == 0
            ? _Note(icon: Icons.emoji_events_outlined, text: l.reviewMistakesNone)
            : _Note(icon: Icons.replay, text: l.reviewMistakesLeft(left)),
      if (!data.answersSaved) _Note(icon: Icons.history, text: l.reviewNotAllSaved),
      if (data.missingQuestions > 0)
        _Note(icon: Icons.info_outline, text: l.reviewMissingQuestions(data.missingQuestions)),
    ];
  }

  /// HSK marks per part (listening / reading / writing, each 0–100, pass
  /// at 60% of the total), for an HSK simulation only.
  List<Widget> _hskMarks(PlayResult result) {
    final l = context.l10n;
    final marks = HskMarks.of(widget.data.categoryType, result);
    if (marks == null) return const [];
    final parts = [
      for (final (key, s) in marks.parts)
        (
          switch (key) {
            'listening' => l.exercisePlayHskListening,
            'reading' => l.exercisePlayHskReading,
            _ => l.exercisePlayHskWriting,
          },
          s,
        ),
    ];
    final total = marks.total;
    final maxTotal = marks.maxTotal;
    final pass = marks.pass;
    final passed = marks.passed;
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.exercisePlayHskMarks,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            for (final (name, s) in parts)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(name)),
                    Text(
                      '${s.scaled}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '  (${s.correct}/${s.total})',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.exercisePlayHskTotal(total, maxTotal, pass),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  passed ? l.exercisePlayHskPassed : l.exercisePlayHskNotPassed,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: passed ? AppColors.success : AppColors.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
    ];
  }
}

/// A recording of the paper at the first question that uses it, with its
/// folded listening script when the worksheet has one.
class _RecordingCard extends StatelessWidget {
  const _RecordingCard({required this.recording, required this.audio});

  final ReviewRecording recording;
  final ReviewAudio audio;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recording.audioUrl.isNotEmpty)
            ReviewAudioBar(
              audio: audio,
              url: recording.audioUrl,
              label: l.exercisePlayListeningRecording,
            ),
          if (recording.script.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Icon(Icons.subject, color: AppColors.teal),
              title: Text(l.reviewScript),
              childrenPadding: const EdgeInsets.only(bottom: 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  recording.script,
                  style: AppTextStyles.question.copyWith(fontSize: 16, height: 1.7),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A sentence about the attempt above its review.
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.teal),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
          ],
        ),
      );
}
