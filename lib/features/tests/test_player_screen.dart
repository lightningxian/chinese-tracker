import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../core/router/leave_guard.dart';
import '../../core/utils/screen_guard.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../l10n/l10n.dart';
import '../../models/placement.dart';
import '../../models/test_track.dart';
import '../../services/exercise_play_service.dart';
import '../../services/test_service.dart';
import '../student/widgets/question_answer_view.dart';
import '../student/widgets/play_layout.dart';
import '../student/widgets/recording_bar.dart' show seekPlayer;
import '../student/widgets/story_pages.dart';
import '../student/widgets/story_view.dart';
import 'test_labels.dart';

/// [sendFailed]: a part could not be sent after a few tries (no
/// connection); its answers stay on the device and the student sends again.
enum TestPlayerPhase {
  loading,
  start,
  playing,
  submitting,
  sendFailed,
  finished,
  error,
}

/// A part that was just sent: by the student, or by the clock at 0.
class PartSentNotice {
  const PartSentNotice(this.partNo, {required this.byClock});

  /// 1-based number of the part that was sent.
  final int partNo;
  final bool byClock;
}

/// ViewModel of the supervised test player. The server owns every clock:
/// each step from `startTest` / `submitTestPart` says how many seconds are
/// left in the open part and how far its recording is. Answers of the open
/// part are kept on the device so a reload does not lose them.
class TestPlayerViewModel extends ChangeNotifier {
  TestPlayerViewModel(this._service,
      {this.token, this.codeId, AudioPlayer? player})
      : player = player ?? AudioPlayer() {
    unawaited(_init());
  }

  final TestPlayBackend _service;
  final String? token;
  String? codeId;

  /// Build 3: a visitor's public placement test (no result card).
  bool get isVisitor => _service.isVisitor;

  /// A visitor's marks and result code at the finish.
  VisitorResult? visitorResult;

  TestPlayerPhase phase = TestPlayerPhase.loading;
  TestFacts? facts;
  TestStep? step;
  Object? error;
  String? resultId;

  /// Answers of the open part.
  final Map<String, PlayAnswer> answers = {};
  int current = 0;
  int secondsLeft = 0;
  DateTime? _deadline;
  Timer? _ticker;
  StreamSubscription<TestAttempt?>? _attemptSub;

  final AudioPlayer player;
  bool recordingPlaying = false;
  bool recordingFinished = false;

  /// The recording needs one tap: after a reload, or when the browser
  /// refused to start the sound by itself (iPhone Safari does this when
  /// `play()` does not follow a tap straight away).
  bool needsTapToResume = false;

  /// The recording of this part has not played yet (the tap button then
  /// says "start" instead of "continue").
  bool recordingNeverPlayed = true;

  /// The recording file did not load (network); the student may try again.
  bool recordingFailed = false;
  StreamSubscription<PlayerState>? _playerSub;
  Timer? _startCheck;
  DateTime _appliedAt = DateTime.now();
  bool _disposed = false;

  /// "5 minutes left" / "1 minute left": [timeWarningSerial] grows each
  /// time a new warning is due; the screen shows it once.
  int timeWarningMinutes = 0;
  int timeWarningSerial = 0;

  /// The part that was just sent ([partNoticeSerial] grows each time).
  PartSentNotice? partNotice;
  int partNoticeSerial = 0;

  void dismissPartNotice() {
    partNotice = null;
    notifyListeners();
  }

  /// A part, a test or a visitor attempt is running: leaving needs a yes.
  bool get running =>
      phase == TestPlayerPhase.playing ||
      phase == TestPlayerPhase.submitting ||
      phase == TestPlayerPhase.sendFailed;

  /// Device storage of this sitting: the attempt id holds the code, the
  /// student and the sitting, so a shared computer or a second sitting
  /// never shows someone else's answers.
  String get _store => _attemptId ?? codeId!;

  bool leftNoticeShown = false;
  int leftCount = 0;

  /// A question's own clip may be played at most [maxClipPlays] times in a
  /// test (proposal Table 9); the count is kept on the device.
  static const maxClipPlays = 2;
  final AudioPlayer clipPlayer = AudioPlayer();
  Map<String, int> clipPlays = {};
  String? playingClip;

  int clipPlaysLeft(PlayQuestion q) =>
      (maxClipPlays - (clipPlays[q.id] ?? 0)).clamp(0, maxClipPlays);

  Future<void> playClip(PlayQuestion q) async {
    if (q.audioUrl.isEmpty || clipPlaysLeft(q) <= 0 || playingClip != null) {
      return;
    }
    clipPlays = {...clipPlays, q.id: (clipPlays[q.id] ?? 0) + 1};
    playingClip = q.id;
    notifyListeners();
    unawaited(TestService.keepClipPlays(_store, clipPlays));
    try {
      await clipPlayer.setUrl(q.audioUrl);
      await clipPlayer.play();
      await clipPlayer.processingStateStream
          .firstWhere((s) => s == ProcessingState.completed);
    } catch (e) {
      debugPrint('test clip: $e');
    } finally {
      playingClip = null;
      notifyListeners();
    }
  }

  bool get partClocks => facts?.partClocks ?? true;
  List<PlayQuestion> get questions => step?.questions ?? const [];

  /// Stories (owner 2026-12-21): a reading text and its questions are one
  /// page; Next and Back move a page at a time.
  List<StoryPage?> get stories {
    final qs = questions;
    if (!identical(qs, _storiesOf)) {
      _storiesOf = qs;
      _stories = StoryPages.of(qs);
    }
    return _stories;
  }

  List<PlayQuestion>? _storiesOf;
  List<StoryPage?> _stories = const [];

  StoryPage? get storyPage => current < stories.length ? stories[current] : null;

  /// First question of the current page.
  int get pageStart => storyPage?.start ?? current;

  /// The current page is the part's last.
  bool get atLastPage => StoryPages.nextIndex(stories, current) >= questions.length;

  void nextPage() => goTo(StoryPages.nextIndex(stories, current));
  void previousPage() => goTo(StoryPages.previousIndex(stories, current));
  bool get hasRecording => (step?.recordingUrl ?? '').isNotEmpty;

  /// Part clocks: the next part cannot start while the recording plays.
  bool get canMoveOn =>
      phase == TestPlayerPhase.playing &&
      !(partClocks && hasRecording && recordingPlaying);

  int get answeredCount => questions.where((q) => answers.containsKey(q.id)).length;

  /// Owner 2026-12-04: questions marked "Check again" (by id), on this
  /// device only.
  final Set<String> flagged = {};

  void toggleFlag(PlayQuestion q) {
    if (!flagged.remove(q.id)) flagged.add(q.id);
    notifyListeners();
  }

  /// The error screen's "Try again": open the test once more.
  Future<void> retryOpen() async {
    error = null;
    phase = TestPlayerPhase.loading;
    notifyListeners();
    if ((facts != null && facts!.started) || step != null) {
      await begin();
    } else {
      await _init();
    }
  }

  Future<void> _init() async {
    try {
      if (token != null) {
        facts = await _service.peek(token!);
        codeId = facts!.codeId;
        if (facts!.started) {
          await begin();
          return;
        }
        phase = TestPlayerPhase.start;
        notifyListeners();
      } else {
        await begin();
      }
    } catch (e) {
      error = e;
      phase = TestPlayerPhase.error;
      notifyListeners();
    }
  }

  /// The student's go on the start screen (or a resume).
  Future<void> begin() async {
    phase = TestPlayerPhase.loading;
    notifyListeners();
    try {
      final s = token != null && (facts == null || !facts!.started)
          ? await _service.start(token: token)
          : await _service.start(codeId: codeId);
      await _apply(s, fresh: true);
      _watchAttempt();
    } catch (e) {
      error = e;
      phase = TestPlayerPhase.error;
      notifyListeners();
    }
  }

  /// The teacher may end the test for everyone: follow the attempt.
  void _watchAttempt() {
    final id = _attemptId;
    if (id == null || _attemptSub != null) return;
    // The attempt id is `{codeId}_{uid}`; the result has the same id.
    _attemptSub = _service.watchAttempt(id).listen((a) {
      if (a == null) return;
      leftCount = a.leftCount;
      if (a.finished && phase != TestPlayerPhase.finished) {
        _finish(_attemptId);
      } else if (a.submitRequested && phase == TestPlayerPhase.playing) {
        // Build 2A: the teacher ended the test for everyone; send what is
        // typed now (the server finishes the attempt after this part).
        endedByTeacher = true;
        unawaited(submitPart(timeUp: true));
      } else {
        notifyListeners();
      }
    });
  }

  String? _attemptId;

  /// The teacher ended the session while this student was sitting.
  bool endedByTeacher = false;

  Future<void> _apply(TestStep s, {required bool fresh}) async {
    step = s;
    // Keep what we know when a reply carries no facts (older server).
    if (s.facts.codeId.isNotEmpty) {
      facts = s.facts;
      codeId = s.facts.codeId;
    }
    if (s.finished) {
      visitorResult = s.visitorResult ?? visitorResult;
      _finish(s.resultId);
      return;
    }
    _attemptId = s.attemptId ?? _attemptId;
    answers
      ..clear()
      ..addAll(await TestService.keptAnswers(_store, s.partIndex));
    clipPlays = await TestService.keptClipPlays(_store);
    current = 0;
    _appliedAt = DateTime.now();
    _deadline = _appliedAt.add(Duration(seconds: s.secondsLeft));
    secondsLeft = s.secondsLeft;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    phase = TestPlayerPhase.playing;
    await _loadRecording(s);
    notifyListeners();
  }

  Future<void> _loadRecording(TestStep s) async {
    await _playerSub?.cancel();
    _startCheck?.cancel();
    recordingPlaying = false;
    recordingFinished = false;
    needsTapToResume = false;
    recordingFailed = false;
    recordingNeverPlayed = true;
    try {
      await player.stop();
    } catch (_) {}
    if (s.recordingUrl.isEmpty) return;
    try {
      final duration = await player.setUrl(s.recordingUrl);
      _playerSub = player.playerStateStream.listen((st) {
        final playing =
            st.playing && st.processingState != ProcessingState.completed;
        final done = st.processingState == ProcessingState.completed;
        if (playing != recordingPlaying || done != recordingFinished) {
          recordingPlaying = playing;
          recordingFinished = done;
          notifyListeners();
        }
      });
      if (!partClocks) return; // free player: the student presses play
      final elapsed = s.elapsedSeconds +
          DateTime.now().difference(_appliedAt).inSeconds;
      if (duration != null && elapsed >= duration.inSeconds) {
        recordingFinished = true;
        return;
      }
      if (elapsed <= 3) {
        _playChecked(Duration.zero);
      } else {
        // A reload or a return: it played before, it continues now.
        recordingNeverPlayed = false;
        needsTapToResume = true;
      }
    } catch (e) {
      debugPrint('test recording: $e');
      recordingFailed = true;
    }
  }

  /// Plays from [from] and checks after 3 s that the sound really moves:
  /// iPhone Safari may refuse a `play()` that does not follow a tap, and
  /// the refusal is not always an error. Then the student gets one big
  /// tap button instead of a silent part.
  void _playChecked(Duration from) {
    _startCheck?.cancel();
    unawaited(player.play().catchError((Object e) {
      debugPrint('test recording play: $e');
      _askForTap();
    }));
    _startCheck = Timer(const Duration(seconds: 3), () {
      if (_disposed || phase != TestPlayerPhase.playing) return;
      if (recordingFinished || recordingFailed) return;
      if (player.position - from < const Duration(milliseconds: 500)) {
        _askForTap();
      } else {
        recordingNeverPlayed = false;
      }
    });
  }

  void _askForTap() {
    if (_disposed || needsTapToResume || recordingFinished || recordingFailed) {
      return;
    }
    unawaited(player.pause().catchError((Object _) {}));
    needsTapToResume = true;
    notifyListeners();
  }

  /// The recording's place by the part clock (it starts with the part).
  Duration _clockPosition() {
    final s = step!;
    final started = _deadline!.subtract(Duration(seconds: s.partSeconds));
    final at = DateTime.now().difference(started);
    return at.isNegative ? Duration.zero : at;
  }

  /// The student's tap: the recording starts (or continues) where the part
  /// clock is.
  Future<void> resumeRecording() async {
    final s = step;
    if (s == null || _deadline == null) return;
    final at = _clockPosition();
    final length = player.duration;
    needsTapToResume = false;
    if (length != null && at >= length) {
      recordingFinished = true;
      notifyListeners();
      return;
    }
    // play() first, in the same tap: iPhone Safari only lets sound start
    // close to the tap, so nothing is awaited before it. The seek follows
    // (a plain one: seekPlayer would pause what was just started).
    _playChecked(at);
    notifyListeners();
    try {
      await player.seek(at);
    } catch (_) {}
  }

  /// One clock for the whole paper: Play and Pause; after the end, Play
  /// starts the recording again.
  Future<void> toggleRecording() async {
    if (recordingPlaying) return player.pause();
    if (recordingFinished) await seekPlayer(player, Duration.zero);
    await player.play();
  }

  /// "Try again" after the recording did not load.
  Future<void> retryRecording() async {
    final s = step;
    if (s == null) return;
    recordingFailed = false;
    notifyListeners();
    await _loadRecording(s);
    // A retry is late by nature: continue where the clock is.
    if (!recordingFailed && !recordingFinished && partClocks) {
      needsTapToResume = false;
      await resumeRecording();
    }
    notifyListeners();
  }

  void _tick() {
    final d = _deadline;
    if (d == null || phase != TestPlayerPhase.playing) return;
    final before = secondsLeft;
    final left = d.difference(DateTime.now()).inSeconds;
    secondsLeft = left < 0 ? 0 : left;
    final partSeconds = step?.partSeconds ?? 0;
    for (final mark in const [300, 60]) {
      if (before > mark && secondsLeft <= mark && partSeconds > mark + 30) {
        timeWarningMinutes = mark ~/ 60;
        timeWarningSerial++;
      }
    }
    notifyListeners();
    if (left <= 0) unawaited(submitPart(timeUp: true));
  }

  void answer(PlayQuestion q, PlayAnswer? a) {
    if (phase != TestPlayerPhase.playing) return;
    if (a == null) {
      answers.remove(q.id);
    } else {
      answers[q.id] = a;
    }
    unawaited(TestService.keepAnswers(_store, step!.partIndex, answers));
    notifyListeners();
  }

  void goTo(int index) {
    if (index < 0 || index >= questions.length) return;
    current = index;
    notifyListeners();
  }

  /// A failure worth trying again: the request did not reach the server or
  /// its answer did not come back.
  static bool isConnectionError(Object e) {
    if (e is FirebaseFunctionsException) {
      return const {
        'unavailable',
        'deadline-exceeded',
        'internal',
        'unknown',
        'cancelled',
      }.contains(e.code);
    }
    return e is TimeoutException;
  }

  /// Waits between tries of a send; tests set it to zero.
  @visibleForTesting
  Duration retryPause = const Duration(seconds: 2);

  /// Submits the open part (the student's confirmation, the clock at 0, or
  /// "Send again"). A lost connection is tried again a few times; the
  /// answers stay on the device until the server has them.
  Future<void> submitPart({bool timeUp = false}) async {
    final s = step;
    if (s == null) return;
    final again = phase == TestPlayerPhase.sendFailed;
    if (phase != TestPlayerPhase.playing && !again) return;
    if (!again && !timeUp && !canMoveOn) return;
    final byClock = timeUp && !again && !endedByTeacher;
    phase = TestPlayerPhase.submitting;
    _ticker?.cancel();
    _startCheck?.cancel();
    notifyListeners();
    for (var attempt = 0; attempt < 4; attempt++) {
      if (attempt > 0) await Future<void>.delayed(retryPause * attempt);
      if (_disposed) return;
      try {
        final next = await _service.submitPart(
            codeId!, s.partIndex, Map.of(answers));
        await TestService.forgetAnswers(_store, s.partIndex);
        try {
          await player.stop();
        } catch (_) {}
        if (next.finished) {
          visitorResult = next.visitorResult ?? visitorResult;
          _finish(next.resultId);
        } else {
          _noticePart(s.partIndex + 1, byClock: byClock);
          await _apply(next, fresh: true);
        }
        return;
      } catch (e) {
        debugPrint('test send: $e');
        if (!isConnectionError(e)) break;
      }
    }
    if (_disposed) return;
    // The server closed the part (clock, teacher) or the connection is
    // still gone: ask the server where the test stands now.
    try {
      final now = await _service.start(codeId: codeId);
      if (now.finished || now.partIndex != s.partIndex) {
        await TestService.forgetAnswers(_store, s.partIndex);
        try {
          await player.stop();
        } catch (_) {}
        if (!now.finished) _noticePart(s.partIndex + 1, byClock: true);
      }
      await _apply(now, fresh: false);
    } catch (e2) {
      error = e2;
      phase = TestPlayerPhase.sendFailed;
      notifyListeners();
    }
  }

  void _noticePart(int partNo, {required bool byClock}) {
    partNotice = PartSentNotice(partNo, byClock: byClock);
    partNoticeSerial++;
  }

  void _finish(String? id) {
    _ticker?.cancel();
    _startCheck?.cancel();
    unawaited(player.stop().catchError((Object _) {}));
    resultId = id ?? _attemptId;
    phase = TestPlayerPhase.finished;
    notifyListeners();
  }

  /// The tab or window lost focus / came back.
  void pageVisibility({required bool visible}) {
    if (phase != TestPlayerPhase.playing || codeId == null) return;
    unawaited(_service.reportEvent(codeId!, left: !visible));
    if (!visible) {
      leftNoticeShown = true;
      notifyListeners();
    }
  }

  void dismissLeftNotice() {
    leftNoticeShown = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _startCheck?.cancel();
    _ticker?.cancel();
    _attemptSub?.cancel();
    _playerSub?.cancel();
    player.dispose();
    clipPlayer.dispose();
    super.dispose();
  }
}

/// The supervised test: start screen, then part by part under the server
/// clock, then the result card.
class TestPlayerScreen extends StatelessWidget {
  const TestPlayerScreen({super.key, this.token, this.codeId, this.backend});

  final String? token;
  final String? codeId;

  /// Build 3: a visitor's backend (public placement test); the signed-in
  /// student's functions when null.
  final TestPlayBackend? backend;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TestPlayerViewModel(backend ?? TestService(),
          token: token, codeId: codeId),
      child: const _PlayerView(),
    );
  }
}

class _PlayerView extends StatefulWidget {
  const _PlayerView();

  @override
  State<_PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<_PlayerView> {
  late final AppLifecycleListener _lifecycle;
  AppLifecycleState _last = AppLifecycleState.resumed;
  bool _navigated = false;
  int _warningShown = 0;
  int _noticeShown = 0;

  /// Back (browser, iPhone swipe, Android) was refused: say why.
  void _held() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(_aboveBar(Text(context.l10n.testsStillRunning)));
  }

  /// While a part runs the router keeps this screen (see [LeaveGuard]).
  void _syncGuard(TestPlayerViewModel vm) {
    if (vm.running) {
      final at = GoRouterState.of(context).uri.toString();
      LeaveGuard.hold(this, at, _held);
    } else {
      LeaveGuard.release(this);
    }
  }

  @override
  void initState() {
    super.initState();
    ScreenGuard.hold(this);
    // On the web, leaving the tab or the window changes the lifecycle state.
    _lifecycle = AppLifecycleListener(onStateChange: (state) {
      final vm = context.read<TestPlayerViewModel>();
      final wasVisible = _last == AppLifecycleState.resumed;
      final visible = state == AppLifecycleState.resumed;
      _last = state;
      if (wasVisible != visible) vm.pageVisibility(visible: visible);
    });
  }

  @override
  void dispose() {
    LeaveGuard.release(this);
    ScreenGuard.release(this);
    _lifecycle.dispose();
    super.dispose();
  }

  /// A short message that floats above Back / Next instead of covering
  /// them (owner test 2026-12-16).
  static SnackBar _aboveBar(Widget content) => SnackBar(
        content: content,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        duration: const Duration(seconds: 5),
      );

  /// Time warnings and "Part 1 sent" as a short message at the bottom.
  void _showNotices(TestPlayerViewModel vm) {
    final l = context.l10n;
    final messages = <String>[];
    if (vm.timeWarningSerial != _warningShown) {
      _warningShown = vm.timeWarningSerial;
      messages.add(l.testsTimeWarning(vm.timeWarningMinutes));
    }
    if (vm.partNoticeSerial != _noticeShown) {
      _noticeShown = vm.partNoticeSerial;
      final n = vm.partNotice;
      // A part closed by the clock gets a banner that stays (in the part).
      if (n != null && !n.byClock) messages.add(l.testsPartSent(n.partNo));
    }
    if (messages.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      for (final m in messages) {
        messenger.showSnackBar(_aboveBar(
            Text(m, style: const TextStyle(fontWeight: FontWeight.w700))));
      }
    });
  }

  Future<void> _confirmNext(TestPlayerViewModel vm) async {
    final l = context.l10n;
    final last = !vm.partClocks || (vm.step?.isLastPart ?? true);
    final missing = vm.questions.length - vm.answeredCount;
    final flagged = [
      for (final (i, q) in vm.questions.indexed)
        if (vm.flagged.contains(q.id)) i + 1,
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(last ? l.testsFinishTitle : l.testsNextPartTitle),
        content: Text([
          if (missing > 0) l.exercisePlayUnansweredWarning(missing),
          if (flagged.isNotEmpty) l.playFlaggedWarning(flagged.join(', ')),
          last ? l.testsFinishBody : l.testsNextPartBody,
        ].join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.exercisePlayKeepAnswering),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(last ? l.testsFinish : l.testsNextPart),
          ),
        ],
      ),
    );
    if (ok == true) await vm.submitPart();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.watch<TestPlayerViewModel>();
    _showNotices(vm);
    _syncGuard(vm);
    if (vm.phase == TestPlayerPhase.finished && !_navigated) {
      _navigated = true;
      final id = vm.resultId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (vm.isVisitor) {
          context.go('/placement/result', extra: vm.visitorResult);
        } else if (id != null) {
          context.pushReplacement('/student/test-result/$id');
        } else {
          context.pop();
        }
      });
    }
    final facts = vm.facts;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.navy,
        // No way out while a part runs; elsewhere an explicit back arrow
        // (the implied one does not show on this pushed route on the web).
        automaticallyImplyLeading: false,
        leading: vm.running
            ? null
            : IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go(vm.isVisitor ? '/placement' : '/student'),
              ),
        title: Text(
          facts == null ? l.testsTitle : '${facts.code} · ${facts.level}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (vm.phase == TestPlayerPhase.playing ||
              vm.phase == TestPlayerPhase.submitting)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: vm.secondsLeft <= 60
                        ? AppColors.error
                        : vm.secondsLeft <= 300
                            ? AppColors.chipAmberFg
                            : AppColors.navy,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    clockText(vm.secondsLeft),
                    style: TextStyle(
                      // Amber chip: its own dark/light pair reads in both
                      // light and dark mode.
                      color: vm.secondsLeft > 60 && vm.secondsLeft <= 300
                          ? AppColors.chipAmberBg
                          : Colors.white,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: switch (vm.phase) {
        TestPlayerPhase.loading ||
        TestPlayerPhase.finished =>
          const Center(child: CircularProgressIndicator()),
        TestPlayerPhase.error => _ProblemScreen(
            icon: Icons.error_outline,
            title: l.testsCouldNotOpen,
            body: testErrorMessage(l, vm.error ?? ''),
            primaryLabel: l.testsTryAgain,
            onPrimary: vm.retryOpen,
            secondaryLabel: vm.isVisitor ? null : l.testsBackToTests,
            onSecondary: () => context.go('/student?tab=tests'),
          ),
        TestPlayerPhase.sendFailed => _ProblemScreen(
            icon: Icons.cloud_off_outlined,
            title: l.testsSendFailedTitle,
            body: l.testsSendFailedBody,
            primaryLabel: l.testsSendAgain,
            onPrimary: () => vm.submitPart(timeUp: true),
          ),
        TestPlayerPhase.start => _StartScreen(vm: vm),
        TestPlayerPhase.playing ||
        TestPlayerPhase.submitting =>
          _PartView(vm: vm, onNext: () => _confirmNext(vm)),
      },
    );
  }
}

class _StartScreen extends StatelessWidget {
  const _StartScreen({required this.vm});

  final TestPlayerViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final f = vm.facts!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (f.placement)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PlacementChip(label: l.placementTestLabel),
                    ),
                  ),
                // Build 9D: a second sitting of the same code is practice.
                if (f.sittingNo > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      l.testsRepeatIntro(f.sittingNo),
                      style: TextStyle(
                          color: AppColors.chipAmberFg, fontWeight: FontWeight.w600),
                    ),
                  ),
                Text(
                  chineseExamType(f.family, f.levelKey),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  [
                    f.code,
                    f.level,
                    if (f.releaseYear != null) '${f.releaseYear}',
                  ].join(' · '),
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < f.parts.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i + 1}. ${f.parts[i].skill.localized(l)} · '
                            '${l.testsQuestionsCount(f.parts[i].questions)}',
                          ),
                        ),
                        Text(
                          l.testsMinutesTotal(f.parts[i].minutes),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 24),
                Text(
                  l.testsRulesTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                for (final rule in [
                  if (f.partClocks) l.testsRulePartClocks else l.testsRuleOneClock,
                  if (f.partClocks) l.testsRuleRecording,
                  l.testsRuleNoBack,
                  l.testsRuleLeaving,
                  if (vm.isVisitor) l.placementRuleNoReview else l.testsRuleOnce,
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline,
                            size: 18, color: AppColors.teal),
                        const SizedBox(width: 8),
                        Expanded(child: Text(rule)),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: vm.begin,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(l.testsStart),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PartView extends StatelessWidget {
  const _PartView({required this.vm, required this.onNext});

  final TestPlayerViewModel vm;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = vm.step!;
    final qs = vm.questions;
    final q = qs.isEmpty ? null : qs[vm.current.clamp(0, qs.length - 1)];
    final story = q == null ? null : vm.storyPage;
    final last = !vm.partClocks || s.isLastPart;
    final playing = vm.phase == TestPlayerPhase.playing;
    final wide = MediaQuery.sizeOf(context).width >= PlayLayout.wideAt;
    final heading = vm.partClocks
        ? '${l.testsPartOf(s.partIndex + 1, s.partCount)} · ${s.skill.localized(l)}'
        : l.testsWholePaper;

    final notice = vm.partNotice;
    final top = <Widget>[
      if (vm.phase == TestPlayerPhase.submitting)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.testsSending,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (notice != null && notice.byClock)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MaterialBanner(
            backgroundColor: AppColors.chipAmberBg,
            leading: Icon(Icons.timer_off_outlined, color: AppColors.chipAmberFg),
            content: Text(
              l.testsPartTimeUp(notice.partNo),
              style: TextStyle(
                color: AppColors.chipAmberFg,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [
              TextButton(
                onPressed: vm.dismissPartNotice,
                child: Text(l.commonOk),
              ),
            ],
          ),
        ),
      if (vm.leftNoticeShown)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MaterialBanner(
            backgroundColor: AppColors.chipAmberBg,
            leading:
                Icon(Icons.visibility_off_outlined, color: AppColors.chipAmberFg),
            content: Text(
              l.testsLeftNotice,
              style: TextStyle(color: AppColors.chipAmberFg),
            ),
            actions: [
              TextButton(
                onPressed: vm.dismissLeftNotice,
                child: Text(l.commonOk),
              ),
            ],
          ),
        ),
      Text(
        heading,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
          fontSize: 17,
        ),
      ),
      const SizedBox(height: 10),
    ];

    final main = <Widget>[
      if (q == null)
        EmptyState(
          icon: Icons.inbox_outlined,
          title: l.testsPartEmptyTitle,
          subtitle: l.testsPartEmptySubtitle,
        )
      else if (story != null) ...[
        if (q.section.isNotEmpty) ...[
          Text(
            q.section,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (!wide) ...[
          StoryCard(story: story.story, blanks: StoryPages.blanks(story, qs, (x) => vm.answers[x.id])),
          const SizedBox(height: 16),
        ],
        StoryQuestions(
          page: story,
          questions: qs,
          answerOf: (x) => vm.answers[x.id],
          onChanged: vm.answer,
          isFlagged: (x) => vm.flagged.contains(x.id),
          onFlag: vm.toggleFlag,
          enabled: playing,
          keyPrefix: '${s.partIndex}-',
          current: vm.current,
        ),
      ]
      else ...[
        Row(
          children: [
            Expanded(
              child: Text(
                l.exercisePlayQuestionOf(vm.current + 1, qs.length),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CheckAgainButton(
              flagged: vm.flagged.contains(q.id),
              onPressed: () => vm.toggleFlag(q),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (q.section.isNotEmpty) ...[
          Text(
            q.section,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (q.audioUrl.isNotEmpty) ...[
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.volume_up_outlined, color: AppColors.teal),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.testsClipPlaysLeft(vm.clipPlaysLeft(q)),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                FilledButton.icon(
                  onPressed: vm.clipPlaysLeft(q) > 0 &&
                          vm.playingClip == null &&
                          !(vm.partClocks && vm.recordingPlaying)
                      ? () => vm.playClip(q)
                      : null,
                  icon: Icon(
                      vm.playingClip == q.id ? Icons.graphic_eq : Icons.play_arrow),
                  label: Text(l.exercisePlayQuestionAudio),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        QuestionAnswerView(
          key: ValueKey('${s.partIndex}-${q.id}'),
          question: q,
          answer: vm.answers[q.id],
          onChanged: (a) => vm.answer(q, a),
          onSubmitted: vm.nextPage,
          enabled: playing,
        ),
      ],
      if (vm.partClocks && vm.hasRecording && vm.recordingPlaying)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            l.testsWaitForRecording,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ),
    ];

    // Two buttons (owner 2026-12-16, phones): Back, and Next question, or
    // on the last question Next part / Finish. "Next part" no longer sits
    // beside "Next question", where a thumb hits it by mistake; the map
    // still jumps to the last question for a student who is done early.
    final atEnd = vm.atLastPage;
    final atStart = vm.pageStart == 0;
    final narrow = MediaQuery.sizeOf(context).width < 400;
    final bottomBar = Row(
      children: [
        if (narrow)
          IconButton.outlined(
            tooltip: l.exercisePlayBack,
            onPressed: atStart ? null : vm.previousPage,
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
            icon: const Icon(Icons.arrow_back),
          )
        else
          OutlinedButton.icon(
            onPressed: atStart ? null : vm.previousPage,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            ),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: Text(l.exercisePlayBack),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: !atEnd
              ? FilledButton.icon(
                  onPressed: vm.nextPage,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: Text(l.exercisePlayNextQuestion),
                )
              : FilledButton.icon(
                  onPressed: vm.canMoveOn ? onNext : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: last ? AppColors.success : AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: vm.phase == TestPlayerPhase.submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(last ? Icons.check : Icons.skip_next),
                  label: Text(last ? l.testsFinish : l.testsNextPart),
                ),
        ),
      ],
    );

    // On a story page the keys answer its first open question.
    final keyQuestion = story == null
        ? q
        : [for (var i = story.start; i <= story.end; i++) qs[i]].firstWhere(
            (x) => !vm.answers.containsKey(x.id),
            orElse: () => qs[story.end]);
    return PlayKeys(
      question: keyQuestion,
      enabled: playing,
      onChoice: (i) {
        if (keyQuestion != null) vm.answer(keyQuestion, PlayAnswer.index(i));
      },
      onNext: atEnd ? null : vm.nextPage,
      onBack: atStart ? null : vm.previousPage,
      child: PlayLayout(
        pageKey: '${s.partIndex}-${story?.start ?? vm.current}',
        map: QuestionMap(
          count: qs.length,
          current: vm.current,
          rail: wide,
          isAnswered: (i) => vm.answers.containsKey(qs[i].id),
          isFlagged: (i) => vm.flagged.contains(qs[i].id),
          onTap: vm.goTo,
          sections: [for (final q in qs) q.section],
        ),
        top: top,
        side: [if (story != null && wide) StoryCard(story: story.story, blanks: StoryPages.blanks(story, qs, (x) => vm.answers[x.id]))],
        // The recording stays in view while the student scrolls through
        // picture choices.
        pinned: [if (vm.hasRecording) _RecordingBar(vm: vm)],
        main: main,
        bottomBar: bottomBar,
      ),
    );
  }
}

/// The part's recording. Part clocks: it starts with the part and has no
/// pause, seek or replay. One clock for the whole paper: play and replay.
class _RecordingBar extends StatelessWidget {
  const _RecordingBar({required this.vm});

  final TestPlayerViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final free = !vm.partClocks;
    // The sound did not start by itself (iPhone) or after a reload: one big
    // button, so nobody sits through a silent part.
    if (!free && vm.needsTapToResume) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.chipAmberBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.chipAmberFg.withValues(alpha: 0.5)),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              vm.recordingNeverPlayed
                  ? l.testsRecordingNeedsTap
                  : l.testsRecordingPaused,
              style: TextStyle(
                color: AppColors.chipAmberFg,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: vm.resumeRecording,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: const Icon(Icons.play_arrow),
              label: Text(vm.recordingNeverPlayed
                  ? l.testsStartRecording
                  : l.testsContinueRecording),
            ),
          ],
        ),
      );
    }
    if (vm.recordingFailed) {
      return AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: AppColors.error),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l.testsRecordingFailed,
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: vm.retryRecording,
              child: Text(l.testsTryAgain),
            ),
          ],
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(
            vm.recordingPlaying ? Icons.graphic_eq : Icons.headphones,
            color: AppColors.teal,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.exercisePlayListeningRecording,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                StreamBuilder<Duration>(
                  stream: vm.player.positionStream,
                  builder: (context, pos) => Text(
                    vm.recordingFinished
                        ? l.testsRecordingDone
                        : '${clockText(pos.data?.inSeconds ?? 0)} / '
                            '${clockText(vm.player.duration?.inSeconds ?? 0)}',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          if (free)
            IconButton.filled(
              tooltip: vm.recordingPlaying ? context.l10n.a11yPause : context.l10n.a11yPlay,
              onPressed: vm.toggleRecording,
              icon: Icon(vm.recordingPlaying ? Icons.pause : Icons.play_arrow),
            ),
        ],
      ),
    );
  }
}

/// The test could not open, or a part could not be sent: what happened in
/// plain words and a way on (never a dead end).
class _ProblemScreen extends StatelessWidget {
  const _ProblemScreen({
    required this.icon,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 52, color: AppColors.textSecondary),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onPrimary,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.refresh),
                label: Text(primaryLabel),
              ),
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onSecondary,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(secondaryLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Placement test" label (start screen, result card, supervision, the
/// Promotion screen).
class PlacementChip extends StatelessWidget {
  const PlacementChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.teal.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.explore_outlined, size: 14, color: AppColors.teal),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.teal,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
