import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/screen_guard.dart';
import '../../core/utils/exercise_utils.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confetti_burst.dart';
import '../../core/widgets/exercise_category_chip.dart';
import '../../core/widgets/score_summary.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise.dart';
import '../../models/exercise_type.dart';
import '../../models/test_track.dart';
import '../../services/auth_service.dart';
import '../../services/exercise_play_service.dart';
import '../../services/firestore_service.dart';
import '../tests/test_labels.dart';
import 'widgets/question_answer_view.dart';
import 'widgets/play_layout.dart';
import 'widgets/story_pages.dart';
import 'widgets/story_view.dart';
import 'exercise_play_view_model.dart';
import '../../core/constants/app_constants.dart';
import '../../models/app_user.dart';

/// Plays one exercise. Questions come from an [ExercisePlaySession]: for a
/// package the server sends them without answer keys; for an older exercise
/// the keys are still in the document. Either way the student answers every
/// question first (moving back and forth freely) and submits once at the
/// end; the session scores the attempt and returns the review shown on the
/// result page. The screen never looks at a key before submit.
///
/// A clock runs from the moment the questions appear. With a time limit on
/// the exercise it counts down and submits by itself at zero.
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  // Review 2026-12-09: the play state and rules live in
  // ExercisePlayViewModel (tested in test/exercise_play_view_model_test.dart);
  // this State keeps the layout, the dialogs and the audio players.
  late final ExercisePlayViewModel _vm;

  /// Listening: one player for the recording of the whole part (it keeps
  /// playing while the student moves between its questions) and one for a
  /// question's own clip.
  final _sectionPlayer = AudioPlayer();
  final _questionPlayer = AudioPlayer();
  final _audio = PlayAudioTracker();
  int _audioIndex = -1;
  bool _audioStopped = false;

  /// Result page: only the questions not fully right (owner 2026-12-18).
  bool _wrongOnly = false;

  ExercisePlaySession? get _session => _vm.session;
  String? get _loadError => _vm.hskSimulationInTests
      ? context.l10n.testsHskSimulationInTests
      : _vm.loadError;
  ExercisePeek? get _peek => _vm.peek;
  Exercise? get _pendingExercise => _vm.pendingExercise;
  int get _currentIndex => _vm.currentIndex;
  Set<String> get _flagged => _vm.flagged;
  int get _elapsedSeconds => _vm.elapsedSeconds;
  bool get _timeUp => _vm.timeUp;
  bool get _finished => _vm.finished;
  bool get _submitting => _vm.submitting;
  PlayQuestion get _question => _vm.question;
  String? get _submitError => _vm.submitError;
  PlayResult? get _result => _vm.result;
  Exercise? get _exercise => _vm.exercise;
  List<PlayQuestion> get _questions => _vm.questions;
  int? get _limitSeconds => _vm.limitSeconds;
  bool get _inProgress => _vm.inProgress;

  @override
  void initState() {
    super.initState();
    ScreenGuard.hold(this);
    final student = context.read<AuthService>().appUser;
    _vm = ExercisePlayViewModel(
      exerciseId: widget.exerciseId,
      source: FirebaseExercisePlaySource(
        firestore: context.read<FirestoreService>(),
        student: student ??
            const AppUser(uid: '', email: '', name: '', role: AppConstants.roleStudent),
      ),
      // Owner 2026-12-16: answers stay on the device until they are sent.
      drafts: student == null ? null : PrefsExerciseDraftStore(student.uid),
    )..addListener(_onVm);
    if (student != null) _vm.load();
  }

  bool _restoredShown = false;

  void _onVm() {
    if (!mounted) return;
    setState(() {});
    if (_vm.restored && !_restoredShown && !_vm.finished) {
      _restoredShown = true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.playAnswersRestored),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      ));
    }
    if (_vm.finished && !_audioStopped) {
      _audioStopped = true;
      unawaited(_sectionPlayer.stop());
      unawaited(_questionPlayer.stop());
    } else if (_vm.questions.isNotEmpty && _vm.currentIndex != _audioIndex) {
      _audioIndex = _vm.currentIndex;
      unawaited(_syncAudio());
    }
  }

  /// Points the two players at the current question's recording(s). The
  /// part recording is left alone while the URL stays the same, so it keeps
  /// playing across the questions of that part.
  Future<void> _syncAudio() async {
    if (_questions.isEmpty) return;
    final load = _audio.next(_vm.question);
    if (load.section != null) await _loadInto(_sectionPlayer, load.section!);
    if (load.question != null) await _loadInto(_questionPlayer, load.question!);
  }

  Future<void> _loadInto(AudioPlayer player, String url) async {
    try {
      await player.stop();
      if (url.isNotEmpty) await player.setUrl(url);
    } catch (e) {
      debugPrint('exercise audio: $e');
    }
  }

  Future<void> _startExam() => _vm.startExam();
  void _onAnswer(PlayAnswer? answer) => _vm.answer(answer);
  void _goTo(int index) => _vm.goTo(index);
  void _back() => _vm.back();
  Future<void> _submit() => _vm.submit();

  /// Standard Course (owner 2026-11-25): the textbook text of the lesson,
  /// read while answering; closing it keeps the answers as they are.
  void _showContext(String text) {
    final l = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              l.exercisePlayLessonText,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              text,
              style: AppTextStyles.question.copyWith(height: 1.8),
            ),
          ],
        ),
      ),
    );
  }

  void _next() {
    if (!_vm.isLast) {
      _vm.next();
    } else {
      _confirmSubmit();
    }
  }

  Future<void> _confirmSubmit() async {
    if (_vm.submitNeedsConfirm) {
      final l = context.l10n;
      final missing = _vm.unansweredCount;
      final flagged = _vm.flaggedNumbers;
      final firstOpen = _questions.indexWhere((q) => !_session!.answers.containsKey(q.id));
      // null = keep answering, 'go' = to the first open question.
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.exercisePlaySubmitNowTitle),
          content: Text([
            if (missing > 0) l.exercisePlayUnansweredWarning(missing),
            if (flagged.isNotEmpty) l.playFlaggedWarning(flagged.join(', ')),
          ].join('\n\n')),
          actions: [
            if (firstOpen >= 0)
              TextButton(
                onPressed: () => Navigator.of(context).pop('go'),
                child: Text(l.playFirstUnanswered(firstOpen + 1)),
              )
            else
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.exercisePlayKeepAnswering),
              ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop('send'),
              child: Text(l.exercisePlaySubmit),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (choice == 'go' && firstOpen >= 0) {
        _goTo(firstOpen);
        return;
      }
      if (choice != 'send') return;
    }
    await _submit();
  }

  /// Answers live only on this page until they are sent: leaving with some
  /// given asks first (owner 2026-12-04).
  Future<void> _leave() async {
    if (_inProgress) {
      final l = context.l10n;
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.playLeaveTitle),
          content: Text(l.playLeaveBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.exercisePlayKeepAnswering),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.playLeave),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/student');
    }
  }

  @override
  void dispose() {
    ScreenGuard.release(this);
    _vm
      ..removeListener(_onVm)
      ..dispose();
    _sectionPlayer.dispose();
    _questionPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final showClock = _session != null && _questions.isNotEmpty;
    final playing = showClock && !_finished;
    // Owner 2026-12-04 (focus mode): a calm bar with the title, the clock and
    // the progress line; leaving while answering asks first.
    return PopScope(
      canPop: !_inProgress,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(_exercise?.title ??
            _pendingExercise?.title ??
            l.commonExerciseFallback),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: l.playLeave,
          onPressed: _leave,
        ),
        bottom: playing
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / _questions.length,
                  backgroundColor: AppColors.border,
                  color: AppColors.teal,
                  minHeight: 4,
                ),
              )
            : null,
        actions: [
          if (showClock && _vm.view != PlayView.result)
            _ClockChip(
              elapsedSeconds: _elapsedSeconds,
              limitSeconds: _limitSeconds,
              stopped: _finished,
            ),
        ],
      ),
      body: switch (_vm.view) {
        PlayView.loading => const Center(child: CircularProgressIndicator()),
        PlayView.notAssigned => EmptyState(
            icon: Icons.lock_outline,
            title: l.exercisePlayNotAvailableTitle,
            subtitle: l.exercisePlayNotAvailableSubtitle,
          ),
        PlayView.legacy => EmptyState(
            icon: Icons.inventory_2_outlined,
            title: l.exercisePlayLegacyTitle,
            subtitle: l.exercisePlayLegacySubtitle,
          ),
        PlayView.attemptUsed => EmptyState(
            icon: Icons.task_alt,
            title: l.exercisePlayAttemptUsedTitle,
            subtitle: l.exercisePlayAttemptUsedSubtitle,
          ),
        PlayView.intro => _buildIntro(),
        PlayView.loadFailed => EmptyState(
            icon: Icons.cloud_off_outlined,
            title: l.exercisePlayLoadFailedTitle,
            subtitle: _loadError ?? '',
          ),
        PlayView.notFound => EmptyState(
            icon: Icons.fitness_center_outlined,
            title: l.exercisePlayNotFoundTitle,
            subtitle: l.exercisePlayNotFoundSubtitle,
          ),
        PlayView.noQuestions => EmptyState(
            icon: Icons.fitness_center_outlined,
            title: l.exercisePlayNoQuestionsTitle,
            subtitle: l.exercisePlayNoQuestionsSubtitle,
          ),
        PlayView.result => _buildResult(),
        PlayView.question => _buildQuestion(),
      },
      ),
    );
  }

  /// Start screen of a one-attempt exam: what it is, how long, one go.
  Widget _buildIntro() {
    final l = context.l10n;
    final peek = _peek!;
    final exercise = _pendingExercise!;
    final minutes = peek.timeLimitMinutes;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AppCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExerciseCategoryChip(category: peek.category),
                const SizedBox(height: 10),
                Text(
                  exercise.title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l.exercisePlayExamIntroTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                _IntroLine(
                  icon: Icons.replay_outlined,
                  text: l.exercisePlayAttemptsInfo,
                ),
                if (minutes != null)
                  _IntroLine(
                    icon: Icons.timer_outlined,
                    text: l.exercisePlayTimeLimit(minutes),
                  ),
                _IntroLine(
                  icon: Icons.list_alt_outlined,
                  text: l.exercisePlayQuestionCount(peek.questionCount),
                ),
                if (peek.attempts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l.exercisePlayEarlierAttempts,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final a in peek.attempts) _AttemptLine(attempt: a),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _startExam,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(peek.finished
                        ? l.exercisePlayStartAttempt(peek.nextAttemptNo)
                        : l.exercisePlayStart),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResult() {
    final l = context.l10n;
    final result = _result;
    if (result == null) {
      if (_submitting) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                l.exercisePlayChecking,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        );
      }
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: l.exercisePlayCouldNotSubmitTitle,
        subtitle: _submitError ?? l.exercisePlayCheckConnection,
        action: FilledButton.icon(
          onPressed: () => _submit(),
          icon: const Icon(Icons.refresh),
          label: Text(l.exercisePlayTryAgain),
        ),
      );
    }

    final answers = _session!.answers;
    bool right(PlayQuestion q) => result.review[q.id]?.correct == true;
    final wrongCount = _questions.where((q) => !right(q)).length;
    final shown = [
      for (final (i, q) in _questions.indexed)
        if (!_wrongOnly || !right(q)) (i, q),
    ];
    final hasSections = _questions.any((q) => q.section.isNotEmpty);
    final stories = _vm.stories;
    final summary = ScoreSummary(
      scorePercent: result.score,
      correctCount: result.correct,
      totalCount: result.total,
      primaryLabel: l.exercisePlayDone,
      // Build 9D: which attempt of a timed exam this was.
      subtitle: result.attemptNo != null && !result.late && !result.pendingMarking
          ? '${l.resultAttemptNo(result.attemptNo!)} · ${_exercise!.title}'
          : result.late
          ? l.exercisePlayLateSubtitle
          : result.pendingMarking
              ? l.playPendingSubtitle
              : _timeUp
              ? l.exercisePlayTimeUpSubtitle
              : _exercise!.title,
      timeLabel: ExerciseUtils.formatClock(result.durationSeconds),
      onPrimaryPressed: () => context.pop(),
      // Owner 2026-12-18: what to do next, above a long review.
      actions: [
        if (_peek == null)
          OutlinedButton.icon(
            onPressed: () => context.pushReplacement('/student/exercise/${widget.exerciseId}'),
            icon: const Icon(Icons.replay, size: 18),
            label: Text(l.exercisePlayTryAgain),
          ),
        FilledButton.icon(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.check, size: 18),
          label: Text(l.exercisePlayDone),
        ),
      ],
      // No review when the server did not send one (older function build).
      details: result.review.isEmpty
          ? _hskMarks(result)
          : [
              ..._hskMarks(result),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.exercisePlayReview,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                        fontSize: 16,
                      ),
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
                _ReviewTile(
                  number: i + 1,
                  question: stories[i] == null
                      ? question
                      : StoryPages.withoutStory(question, stories[i]!.story, blank: l.playBlank),
                  check: result.review[question.id],
                  given: answers[question.id],
                ),
              ],
            ],
    );
    if (result.score < 70 || result.pendingMarking) return summary;
    return Stack(
      children: [
        summary,
        const Positioned.fill(child: ConfettiBurst()),
      ],
    );
  }

  Widget _buildQuestion() {
    final l = context.l10n;
    final exercise = _exercise!;
    final question = _question;
    final isLast = _vm.isLast;
    final passage = _session!.passage;
    final wide = MediaQuery.sizeOf(context).width >= PlayLayout.wideAt;
    final flagged = _flagged.contains(question.id);
    final story = _vm.storyPage;
    // A story's page starts at its first question (sections, instructions).
    final first = story?.start ?? _currentIndex;

    // The instructions once, at the start of each section (owner 2026-12-18:
    // the same card on every question pushed the question down).
    final sectionStart = first == 0 ||
        _questions[first - 1].section != question.section;
    final top = <Widget>[
      if (exercise.instructions.isNotEmpty && sectionStart) ...[
        AppCard(
          child: Text(
            exercise.instructions,
            style: const TextStyle(height: 1.5),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (question.section.isNotEmpty) ...[
        Text(
          question.section,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];

    // The recordings stay in view while the question scrolls (owner
    // 2026-12-16, as in Tests).
    final pinned = <Widget>[
      if (question.sectionAudioUrl.isNotEmpty)
        _AudioBar(
          player: _sectionPlayer,
          label: l.exercisePlayListeningRecording,
        ),
      if (question.sectionAudioUrl.isNotEmpty && question.audioUrl.isNotEmpty)
        const SizedBox(height: 8),
      if (question.audioUrl.isNotEmpty)
        _AudioBar(
          player: _questionPlayer,
          label: l.exercisePlayQuestionAudio,
        ),
    ];

    // The reading text and the lesson text: their own page on a wide
    // screen (the lesson text open beside the question, not in a sheet).
    final side = <Widget>[
      // Owner 2026-12-21: a story beside its questions on a wide screen.
      if (story != null && wide) ...[
        StoryCard(
                story: story.story,
                blanks: StoryPages.blanks(story, _questions, (q) => _session!.answers[q.id]),
              ),
        const SizedBox(height: 16),
      ],
      if (passage.isNotEmpty) ...[
        AppCard(
          child: SelectableText(
            passage,
            style: AppTextStyles.question.copyWith(fontSize: 20, height: 1.9),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (question.context.isNotEmpty)
        if (wide) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.exercisePlayLessonText,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  question.context,
                  style: AppTextStyles.question.copyWith(height: 1.8),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else ...[
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => _showContext(question.context),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: Text(l.exercisePlayLessonText),
            ),
          ),
          const SizedBox(height: 12),
        ],
    ];

    final main = story != null
        ? <Widget>[
            if (!wide) ...[
              StoryCard(
                story: story.story,
                blanks: StoryPages.blanks(story, _questions, (q) => _session!.answers[q.id]),
              ),
              const SizedBox(height: 16),
            ],
            StoryQuestions(
              page: story,
              questions: _questions,
              answerOf: (q) => _session!.answers[q.id],
              onChanged: _vm.answerFor,
              isFlagged: (q) => _flagged.contains(q.id),
              onFlag: (q) => _vm.toggleFlag(q.id),
              enabled: !_finished,
            ),
          ]
        : <Widget>[
      Row(
        children: [
          Expanded(
            // One way to say where you are (owner 2026-12-18).
            child: Text(
              l.exercisePlayQuestionOf(_currentIndex + 1, _questions.length),
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          CheckAgainButton(
            flagged: flagged,
            onPressed: () => _vm.toggleFlag(question.id),
          ),
        ],
      ),
      const SizedBox(height: 16),
      QuestionAnswerView(
        key: ValueKey(question.id),
        question: question,
        answer: _session!.answers[question.id],
        onChanged: _onAnswer,
        onSubmitted: _next,
        enabled: !_finished,
      ),
    ];

    final bottomBar = Row(
      children: [
        OutlinedButton.icon(
          onPressed: first == 0 ? null : _back,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          ),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text(l.exercisePlayBack),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: _next,
            style: FilledButton.styleFrom(
              backgroundColor: isLast ? AppColors.success : AppColors.navy,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: Icon(isLast ? Icons.check : Icons.arrow_forward, size: 18),
            label: Text(isLast ? l.exercisePlaySubmitAnswers : l.exercisePlayNextQuestion),
          ),
        ),
      ],
    );

    final answers = _session!.answers;
    // On a story page the keys answer its first open question.
    final keyQuestion = story == null
        ? question
        : [
            for (var i = story.start; i <= story.end; i++) _questions[i],
          ].firstWhere((q) => !answers.containsKey(q.id),
            orElse: () => _questions[story.end]);
    return PlayKeys(
      question: keyQuestion,
      enabled: !_finished,
      onChoice: (i) => _vm.answerFor(keyQuestion, PlayAnswer.index(i)),
      onNext: _next,
      onBack: first == 0 ? null : _back,
      child: PlayLayout(
        map: QuestionMap(
          count: _questions.length,
          current: _currentIndex,
          rail: wide,
          isAnswered: (i) => answers.containsKey(_questions[i].id),
          isFlagged: (i) => _flagged.contains(_questions[i].id),
          onTap: _goTo,
          sections: [for (final q in _questions) q.section],
          // Owner 2026-12-18: Submit lives in the overview and the rail, not
          // in the middle of every question.
          onSubmit: _finished ? null : _confirmSubmit,
        ),
        pinned: pinned,
        top: top,
        side: side,
        main: main,
        bottomBar: bottomBar,
      ),
    );
  }

  /// HSK marks per part (listening / reading / writing, each 0–100, pass
  /// at 60% of the total), for an HSK simulation only.
  List<Widget> _hskMarks(PlayResult result) {
    final l = context.l10n;
    final marks = HskMarks.of(_session?.category, result);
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

/// Elapsed time, or the time left when the exercise has a limit (red in the
/// last minute). Freezes once the attempt is submitted.
class _ClockChip extends StatelessWidget {
  const _ClockChip({
    required this.elapsedSeconds,
    required this.limitSeconds,
    required this.stopped,
  });

  final int elapsedSeconds;
  final int? limitSeconds;
  final bool stopped;

  @override
  Widget build(BuildContext context) {
    final limit = limitSeconds;
    final remaining = limit == null ? null : max(0, limit - elapsedSeconds);
    final urgent = !stopped && remaining != null && remaining <= 60;
    final color = urgent ? AppColors.error : AppColors.navy;
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: urgent ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            remaining == null ? Icons.timer_outlined : Icons.hourglass_bottom,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            ExerciseUtils.formatClock(remaining ?? elapsedSeconds),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// One question on the result page: what the student answered and, when it
/// was wrong or skipped, the right answer.
class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.number,
    required this.question,
    required this.check,
    required this.given,
  });

  final int number;
  final PlayQuestion question;
  final AnswerCheck? check;
  final PlayAnswer? given;

  String _prompt(AppLocalizations l) {
    if (question.type == ExerciseType.pictureSentence) {
      return l.exercisePlayReviewPictureSentence(question.keyword);
    }
    if (question.prompt.isNotEmpty) return question.prompt;
    if (question.isCompose) return l.exercisePlayReviewCompose;
    return l.exercisePlayReviewQuestionNumber(number);
  }

  String? get _yourAnswer {
    final a = given;
    if (a == null) return null;
    final index = a.index;
    if (index != null) return _option(index);
    final order = a.order;
    if (order != null) return order.join(' ');
    // Fill in the blanks: one line per blank.
    if (question.type == ExerciseType.fillBlanks) {
      return a.text?.split('\n').join(' / ');
    }
    return a.text;
  }

  String? _correctAnswer(AppLocalizations l) {
    final c = check;
    if (c == null) return null;
    final index = c.correctIndex;
    if (index != null && !question.isCompose && !question.isTyped) {
      return _option(index);
    }
    if (c.correctOrder.isNotEmpty) return c.correctOrder.join(' ');
    if (c.accepted.isNotEmpty) return c.accepted.join(' / ');
    if (c.keyword.isNotEmpty) return l.exercisePlayReviewKeywordKey(c.keyword);
    return null;
  }

  /// A choice as the review shows it. Text choices are shuffled on screen,
  /// so their letter would not match what the student saw (owner 2026-12-18:
  /// "B hello" came back as "A. hello"): the text alone. Pictures and the
  /// word bank keep their letters, which are shown in their own order.
  String _option(int index) {
    final options = question.options;
    final letter = String.fromCharCode(65 + index);
    if (question.hasPictureOptions) return letter;
    if (index < 0 || index >= options.length) return letter;
    return question.usesWordBank ? '$letter. ${options[index]}' : options[index];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = check;
    final correct = c?.correct == true;
    final skipped = given == null;
    // Build 2A: half credit, or waiting for the teacher (free writing).
    final waiting = c?.needsMarking == true;
    final half = c?.isHalf == true;
    final color = correct
        ? AppColors.success
        : skipped
            ? AppColors.textSecondary
            : (waiting || half)
                ? AppColors.chipAmberFg
                : AppColors.error;
    final yours = _yourAnswer;
    final key = correct ? null : _correctAnswer(l);
    final explanation = c?.explanation.trim() ?? '';

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              correct
                  ? Icons.check
                  : skipped
                      ? Icons.remove
                      : waiting
                          ? Icons.hourglass_top
                          : half
                              ? Icons.star_half
                              : Icons.close,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. ${_prompt(l)}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.question.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  yours == null
                      ? l.exercisePlayNotAnswered
                      : l.exercisePlayYourAnswer(yours),
                  style: TextStyle(color: color, fontSize: 14),
                ),
                if (waiting)
                  Text(
                    half ? l.playHalfWaiting : l.playWaitingForTeacher,
                    style: TextStyle(color: AppColors.chipAmberFg, fontSize: 13),
                  )
                else if (half)
                  // Fill in the blanks: the share of blanks right, final.
                  Text(
                    l.playPartRight(((c!.credit ?? 0) * 100).round()),
                    style: TextStyle(color: AppColors.chipAmberFg, fontSize: 13),
                  ),
                if ((c?.keywords ?? const []).isNotEmpty)
                  Text(
                    l.bankTextKeywords(c!.keywords.join(', ')),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                if (key != null)
                  Text(
                    l.exercisePlayCorrectAnswer(key),
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (explanation.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      explanation,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Play / pause and the time of one recording.
class _AudioBar extends StatelessWidget {
  const _AudioBar({required this.player, required this.label});

  final AudioPlayer player;
  final String label;

  static String _clock(Duration? d) {
    if (d == null) return '--:--';
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: StreamBuilder<PlayerState>(
        stream: player.playerStateStream,
        builder: (context, snap) {
          final state = snap.data;
          final playing = state?.playing == true &&
              state?.processingState != ProcessingState.completed;
          final loading = state?.processingState == ProcessingState.loading ||
              state?.processingState == ProcessingState.buffering;
          return Row(
            children: [
              IconButton.filled(
                tooltip: playing ? context.l10n.a11yPause : context.l10n.a11yPlay,
                onPressed: loading
                    ? null
                    : () async {
                        if (playing) {
                          await player.pause();
                        } else {
                          if (state?.processingState ==
                              ProcessingState.completed) {
                            await player.seek(Duration.zero);
                          }
                          await player.play();
                        }
                      },
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(playing ? Icons.pause : Icons.play_arrow),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                    StreamBuilder<Duration>(
                      stream: player.positionStream,
                      builder: (context, pos) => Text(
                        '${_clock(pos.data)} / ${_clock(player.duration)}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '0:00',
                onPressed: () => player.seek(Duration.zero),
                icon: const Icon(Icons.replay),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _IntroLine extends StatelessWidget {
  const _IntroLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.teal),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
        ],
      ),
    );
  }
}

/// Build 9D: one earlier attempt on the exam start screen: number, date,
/// score and the marks per part.
class _AttemptLine extends StatelessWidget {
  const _AttemptLine({required this.attempt});

  final AttemptSummary attempt;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final a = attempt;
    final when = a.submittedAt == null
        ? ''
        : DateFormat('d MMM yyyy, HH:mm', l.localeName).format(a.submittedAt!);
    String skill(String key) {
      for (final t in TestSkill.values) {
        if (t.value == key) return t.localized(l);
      }
      return key;
    }

    final parts = [
      for (final e in a.bySkill.entries) '${skill(e.key)} ${e.value.scaled}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(l.resultAttemptNo(a.attemptNo),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(
              [
                when,
                a.late
                    ? l.resultLate
                    : a.pendingMarking
                        ? l.playPendingSubtitle
                        : '${a.score}%',
                if (parts.isNotEmpty) parts,
              ].where((x) => x.isNotEmpty).join(' · '),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
