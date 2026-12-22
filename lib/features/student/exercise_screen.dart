import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../core/session/active_firebase.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/screen_guard.dart';
import '../../core/utils/exercise_utils.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/exercise_category_chip.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise.dart';
import '../../models/exercise_review.dart';
import '../../models/test_track.dart';
import '../../services/auth_service.dart';
import '../../services/exercise_play_service.dart';
import '../../services/firestore_service.dart';
import '../tests/test_labels.dart';
import 'widgets/question_answer_view.dart';
import 'widgets/play_layout.dart';
import 'widgets/recording_bar.dart';
import 'widgets/story_pages.dart';
import 'widgets/story_view.dart';
import 'exercise_play_view_model.dart';
import 'exercise_result_view.dart';
import '../../core/constants/app_constants.dart';
import '../../models/app_user.dart';

/// Plays one exercise. Questions come from an [ExercisePlaySession]: for a
/// package the server sends them without answer keys; for an older exercise
/// the keys are still in the document. Either way the student answers every
/// question first (moving back and forth freely) and submits once at the
/// end; the session scores the attempt and returns the review shown on the
/// result page. The screen never looks at a key before submit.
///
/// With a time limit the clock starts at the Start button, counts down and
/// submits by itself at zero; without one it counts the time the exercise is
/// open.
///
/// [ExerciseScreen.mistakes] plays My mistakes (owner 2026-12-22): the same
/// player with the questions the student got wrong. It saves no result.
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({super.key, required this.exerciseId, this.source})
      : mistakes = false,
        resultId = null;

  const ExerciseScreen.mistakes({super.key, this.resultId, this.source})
      : mistakes = true,
        exerciseId = '';

  final String exerciseId;
  final bool mistakes;

  /// My mistakes: only the wrong ones of this result; null = the ones due.
  final String? resultId;

  /// Tests give their own data; null = the server.
  final ExercisePlaySource? source;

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
  final _sectionRecording = PlayRecording(AudioPlayer());
  final _questionRecording = PlayRecording(AudioPlayer());
  int _audioIndex = -1;
  bool _audioStopped = false;
  late final AppLifecycleListener _lifecycle;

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
      source: widget.source ??
          (widget.mistakes
              ? MistakesPlaySource(resultId: widget.resultId)
              : FirebaseExercisePlaySource(
                  firestore: context.read<FirestoreService>(),
                  student: student ??
                      const AppUser(uid: '', email: '', name: '', role: AppConstants.roleStudent),
                )),
      // Owner 2026-12-16: answers stay on the device until they are sent. A
      // round of My mistakes is short and starts fresh each time. A preview
      // keeps nothing: the drafts are named after the student (2026-12-22).
      drafts: student == null || widget.mistakes || ActiveFirebase.isPreview
          ? null
          : PrefsExerciseDraftStore(student.uid),
    )..addListener(_onVm);
    _lifecycle = AppLifecycleListener(
      onHide: () => _vm.setAway(true),
      onShow: () => _vm.setAway(false),
    );
    if (student != null) _vm.load();
  }

  bool _restoredShown = false;

  void _onVm() {
    if (!mounted) return;
    setState(() {});
    final dropped = _vm.droppedAnswers;
    if ((_vm.restored || dropped > 0) && !_vm.loading && !_restoredShown && !_vm.finished) {
      _restoredShown = true;
      final l = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text([
          if (_vm.restored) l.playAnswersRestored,
          if (dropped > 0) l.playAnswersDropped(dropped),
        ].join('\n')),
        duration: Duration(seconds: dropped > 0 ? 8 : 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      ));
    }
    if (_vm.finished && !_audioStopped) {
      _audioStopped = true;
      unawaited(_sectionRecording.show(''));
      unawaited(_questionRecording.show(''));
    } else if (!_vm.finished &&
        _vm.questions.isNotEmpty &&
        _vm.currentIndex != _audioIndex) {
      _audioIndex = _vm.currentIndex;
      // The part recording is left alone while its address stays the same,
      // so it keeps playing across the questions of that part.
      unawaited(_sectionRecording.show(_vm.question.sectionAudioUrl));
      unawaited(_questionRecording.show(_vm.question.audioUrl));
    }
  }

  Future<void> _startExam() => _vm.startExam();
  void _onAnswer(PlayAnswer? answer) => _vm.answer(answer);
  void _jumpTo(int index) => _vm.jumpTo(index);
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

  /// Sending always asks once (owner 2026-12-22).
  Future<void> _confirmSubmit() async {
    final l = context.l10n;
    final missing = _vm.unansweredCount;
    final flagged = _vm.flaggedNumbers;
    final firstOpen = _questions.indexWhere((q) => !_session!.answers.containsKey(q.id));
    // null = keep answering, 'go' = to the first open question.
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(missing > 0
            ? l.exercisePlaySubmitNowTitle
            : l.playAllAnsweredTitle(_questions.length)),
        content: missing == 0 && flagged.isEmpty
            ? null
            : Text([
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
    // The clock may have sent it while the question was open.
    if (!mounted || _vm.finished) return;
    if (choice == 'go' && firstOpen >= 0) _jumpTo(firstOpen);
    if (choice == 'send') await _submit();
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
          // A preview keeps no answers on the device either.
          content: Text(widget.mistakes || ActiveFirebase.isPreview
              ? l.playLeaveBodyMistakes
              : _limitSeconds == null
                  ? l.playLeaveBodyPractice
                  : l.playLeaveBody),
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
    _close();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.mistakes ? '/student?tab=exercises' : '/student');
    }
  }

  @override
  void dispose() {
    ScreenGuard.release(this);
    _vm
      ..removeListener(_onVm)
      ..dispose();
    _lifecycle.dispose();
    _sectionRecording.dispose();
    _questionRecording.dispose();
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
        title: Text(widget.mistakes
            ? l.mistakesTitle
            : _exercise?.title ??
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
        PlayView.nothingLeft => EmptyState(
            icon: Icons.task_alt,
            title: l.playMistakesNoneTitle,
            subtitle: l.playMistakesNoneSubtitle,
            action: FilledButton(
              onPressed: _close,
              child: Text(l.exercisePlayDone),
            ),
          ),
        PlayView.loadFailed => EmptyState(
            icon: Icons.cloud_off_outlined,
            title: l.exercisePlayLoadFailedTitle,
            subtitle: _loadError ?? '',
            action: _vm.hskSimulationInTests
                ? null
                : FilledButton.icon(
                    onPressed: _vm.retryLoad,
                    icon: const Icon(Icons.refresh),
                    label: Text(l.exercisePlayTryAgain),
                  ),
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

  /// Start screen of a package with a clock: what it is and how long; an
  /// exam also says how attempts work and shows the earlier ones.
  Widget _buildIntro() {
    final l = context.l10n;
    final peek = _peek!;
    final exercise = _pendingExercise!;
    final minutes = peek.timeLimitMinutes ?? exercise.timeLimitMinutes;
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
                if (peek.oneAttempt)
                  _IntroLine(
                    icon: Icons.replay_outlined,
                    text: l.exercisePlayAttemptsInfo,
                  )
                else
                  _IntroLine(
                    icon: Icons.play_circle_outline,
                    text: l.playClockStartsInfo,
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

    final wrong = result.wrongIds(_questions);
    final view = ExerciseResultView(
      data: ExerciseReviewData.fromSession(_session!, result),
      timeUp: _timeUp,
      saved: !ActiveFirebase.isPreview,
      onDone: _close,
      onTryAgain: !widget.mistakes
          ? () => context.pushReplacement('/student/exercise/${widget.exerciseId}')
          : wrong.isEmpty
              ? null
              : () => context.pushReplacement(_mistakesPath(widget.resultId)),
      // Not from an exam, and a round of My mistakes has no saved result.
      onPractiseWrong: wrong.isEmpty || _vm.isExam || result.resultId.isEmpty
          ? null
          : () => context.push(_mistakesPath(result.resultId)),
    );
    if (!ActiveFirebase.isPreview) return view;
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.teal.withValues(alpha: 0.12),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            l.previewNotSaved,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
          ),
        ),
        Expanded(child: view),
      ],
    );
  }

  static String _mistakesPath(String? resultId) => Uri(
        path: '/student/mistakes',
        queryParameters: resultId == null ? null : {'result': resultId},
      ).toString();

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
        RecordingBar(
          recording: _sectionRecording,
          practice: !_vm.isExam,
          label: l.exercisePlayListeningRecording,
        ),
      if (question.sectionAudioUrl.isNotEmpty && question.audioUrl.isNotEmpty)
        const SizedBox(height: 8),
      if (question.audioUrl.isNotEmpty)
        RecordingBar(
          recording: _questionRecording,
          practice: !_vm.isExam,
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
              current: _currentIndex,
              jumps: _vm.jumps,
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
        // On the last question Done only closes the keyboard.
        onSubmitted: isLast ? null : _next,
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
        pageKey: first,
        map: QuestionMap(
          count: _questions.length,
          current: _currentIndex,
          rail: wide,
          isAnswered: (i) => answers.containsKey(_questions[i].id),
          isFlagged: (i) => _flagged.contains(_questions[i].id),
          onTap: _jumpTo,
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
