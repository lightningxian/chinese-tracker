// The review of an attempt (owner 2026-12-22): the header while answers wait
// for a teacher, pictures, recordings with their script, the teacher's marks
// and words, the word help, and the page that opens a saved attempt again.
import 'dart:async';

import 'package:chinese_tracker/features/quiz/quiz_voice.dart';
import 'package:chinese_tracker/features/student/exercise_result_view.dart';
import 'package:chinese_tracker/features/student/exercise_review_page.dart';
import 'package:chinese_tracker/features/student/exercise_review_view_model.dart';
import 'package:chinese_tracker/features/student/widgets/review_audio.dart';
import 'package:chinese_tracker/features/student/widgets/review_recordings.dart';
import 'package:chinese_tracker/features/student/widgets/review_tile.dart';
import 'package:chinese_tracker/l10n/l10n.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/exercise_review.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/auth_service.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

const _choice = PlayQuestion(
    id: 'c', type: ExerciseType.multipleChoice, prompt: 'one', options: ['A1', 'B1']);
const _essay = PlayQuestion(id: 'e', type: ExerciseType.essay, prompt: 'write');
const _picture = PlayQuestion(
  id: 'p',
  type: ExerciseType.multipleChoice,
  prompt: 'three',
  options: ['A', 'B', 'C'],
  optionImageUrls: ['https://x/a.png', 'https://x/b.png', 'https://x/c.png'],
);
const _right = AnswerCheck(correct: true, credit: 1, correctIndex: 0);
const _wrong = AnswerCheck(correct: false, credit: 0, correctIndex: 1);

ExerciseReviewData _data({
  List<PlayQuestion> questions = const [_choice],
  Map<String, PlayAnswer> answers = const {'c': PlayAnswer.index(0)},
  Map<String, AnswerCheck> review = const {'c': _wrong},
  int score = 0,
  int? total,
  bool pending = false,
  int open = 0,
  bool late = false,
  int? left,
  String category = 'exercise',
  bool answersSaved = true,
  int missing = 0,
  List<ReviewTranscript> transcripts = const [],
  Map<String, List<ReviewWord>> words = const {},
}) =>
    ExerciseReviewData(
      resultId: 'r1',
      exerciseId: 'ex1',
      title: 'Lesson 3',
      category: category,
      studentId: 'u1',
      studentName: 'Ani',
      answersSaved: answersSaved,
      missingQuestions: missing,
      questions: questions,
      answers: answers,
      result: PlayResult(
        score: score,
        correct: review.values.where((c) => c.correct).length,
        total: total ?? questions.length,
        review: review,
        pendingMarking: pending,
        open: open,
        late: late,
        left: left,
        transcripts: transcripts,
        words: words,
      ),
    );

class _Voice implements QuizVoice {
  _Voice(this.has);
  final bool has;
  final said = <String>[];
  @override
  Future<bool> ready() async => has;
  @override
  Future<void> say(String text) async => said.add(text);
  @override
  Future<void> stop() async {}
}

class _Player extends Fake implements AudioPlayer {
  _Player({this.failures = 0});
  int failures;

  /// The browser refuses the next play(): with an error, or silently.
  Object? refusal;
  bool stuck = false;
  final urls = <String>[];
  final calls = <String>[];
  final _states = StreamController<PlayerState>.broadcast();
  @override
  bool playing = false;
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration position = Duration.zero;
  @override
  Duration? duration;
  @override
  Stream<PlayerState> get playerStateStream async* {
    yield PlayerState(playing, processingState);
    yield* _states.stream;
  }

  @override
  Stream<Duration> get positionStream => Stream.value(position);
  void _tell() => _states.add(PlayerState(playing, processingState));

  @override
  Future<Duration?> setUrl(String url,
      {Map<String, String>? headers, Duration? initialPosition, bool preload = true, dynamic tag}) async {
    urls.add(url);
    if (failures > 0) {
      failures--;
      throw Exception('no connection');
    }
    processingState = ProcessingState.ready;
    position = Duration.zero;
    return duration = const Duration(seconds: 60);
  }

  @override
  Future<void> play() async {
    // As in just_audio: still "playing" after the end, so nothing happens.
    if (playing) return;
    playing = true;
    calls.add('play');
    _tell();
    if (refusal case final e?) {
      refusal = null;
      throw e;
    }
    if (!stuck) position += const Duration(seconds: 1);
  }

  @override
  Future<void> pause() async {
    playing = false;
    calls.add('pause');
    _tell();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    this.position = position ?? Duration.zero;
    calls.add('seek ${this.position.inSeconds}');
  }

  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');
  @override
  Future<void> dispose() async => calls.add('dispose');
}

class _Auth extends ChangeNotifier implements AuthService {
  _Auth(this.appUser);
  @override
  final AppUser? appUser;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Source implements ExerciseReviewSource {
  _Source(this.answers);
  final List<Object> answers;
  int asked = 0;
  @override
  Future<ExerciseReviewData> review(String resultId) async {
    final a = answers[asked++];
    if (a is ExerciseReviewData) return a;
    throw a;
  }
}

Future<AppLocalizations> _show(WidgetTester tester, Widget child,
    {Size size = const Size(420, 2600), String lang = 'en'}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: Locale(lang),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ));
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byWidget(child)));
}

void main() {
  group('header', () {
    testWidgets('waiting for the teacher: no 0%, says how many', (tester) async {
      final l = await _show(
        tester,
        ExerciseResultView(
          data: _data(
            questions: const [_choice, _essay],
            answers: const {'c': PlayAnswer.index(0), 'e': PlayAnswer.text('我很好')},
            review: const {'c': _right, 'e': AnswerCheck(correct: false, credit: 0, needsMarking: true)},
            pending: true,
            open: 1,
          ),
          onDone: () {},
        ),
      );
      expect(find.text(l.reviewSentWaiting(1)), findsOneWidget);
      expect(find.text('Sent. Your teacher will mark 1 answer'), findsOneWidget);
      expect(find.text(l.reviewSoFar(1, 1)), findsOneWidget);
      expect(find.text('0%'), findsNothing);
      expect(find.text(l.scoreSummaryHard), findsNothing);
      // Waiting writing is not a wrong answer.
      expect(find.text(l.playReviewWrongOnly(1)), findsNothing);
    });

    testWidgets('honest words by score', (tester) async {
      for (final (score, words) in [
        (95, (AppLocalizations l) => l.scoreSummaryPassed),
        (75, (AppLocalizations l) => l.scoreSummaryGood),
        (50, (AppLocalizations l) => l.scoreSummaryKeepPracticing),
        (20, (AppLocalizations l) => l.scoreSummaryHard),
      ]) {
        final l = await _show(tester,
            ExerciseResultView(data: _data(score: score), reopened: true, onDone: () {}));
        expect(find.text(words(l)), findsOneWidget, reason: '$score');
        expect(find.textContaining('improving'), findsNothing);
      }
    });

    testWidgets('practise button: only with wrong ones, never for an exam', (tester) async {
      var tapped = 0;
      Widget view(ExerciseReviewData data) => ExerciseResultView(
          data: data, reopened: true, onDone: () {}, onPractiseWrong: () => tapped++);
      var l = await _show(tester, view(_data()));
      await tester.tap(find.text(l.reviewPractiseWrong(1)));
      expect(tapped, 1);
      l = await _show(tester, view(_data(category: 'exam')));
      expect(find.text(l.reviewPractiseWrong(1)), findsNothing);
      l = await _show(tester, view(_data(review: const {'c': _right}, score: 100)));
      expect(find.byIcon(Icons.fitness_center), findsNothing);
    });

    testWidgets('a mistakes round says what is left; an old attempt what is missing', (tester) async {
      var l = await _show(tester, ExerciseResultView(data: _data(left: 4), onDone: () {}));
      expect(find.text(l.reviewMistakesLeft(4)), findsOneWidget);
      l = await _show(tester, ExerciseResultView(data: _data(left: 0), onDone: () {}));
      expect(find.text(l.reviewMistakesNone), findsOneWidget);
      l = await _show(
          tester,
          ExerciseResultView(
              data: _data(answersSaved: false, answers: const {}, missing: 2),
              reopened: true,
              onDone: () {}));
      expect(find.text(l.reviewNotAllSaved), findsOneWidget);
      expect(find.text(l.reviewMissingQuestions(2)), findsOneWidget);
      expect(find.text(l.exercisePlayNotAnswered), findsNothing);
      expect(find.text(l.exercisePlayCorrectAnswer('B1')), findsOneWidget);
    });

    testWidgets('someone else reads it: name, no advice, "Answer"', (tester) async {
      final l = await _show(
          tester, ExerciseResultView(data: _data(), reopened: true, staff: true, onDone: () {}));
      expect(find.textContaining('Ani · Lesson 3'), findsOneWidget);
      expect(find.text(l.reviewAnswerOf('A1')), findsOneWidget);
      expect(find.text(l.exercisePlayYourAnswer('A1')), findsNothing);
      expect(find.text(l.scoreSummaryHard), findsNothing);
    });
  });

  group('question', () {
    testWidgets('the whole question text, pictures of both choices, also right, no key', (tester) async {
      final long = List.filled(30, '很长的句子').join('，');
      final l = await _show(
        tester,
        ExerciseResultView(
          data: _data(
            questions: [
              PlayQuestion(id: 'c', type: ExerciseType.multipleChoice, prompt: long, options: const ['A1', 'B1']),
              _picture,
              const PlayQuestion(id: 'o', type: ExerciseType.composeSentences, prompt: '', segments: ['去', '我']),
              const PlayQuestion(id: 'n', type: ExerciseType.multipleChoice, prompt: 'four', options: ['x', 'y']),
            ],
            answers: const {
              'c': PlayAnswer.index(0),
              'p': PlayAnswer.index(1),
              'o': PlayAnswer.order(['去', '我']),
              'n': PlayAnswer.index(0),
            },
            review: const {
              'c': _right,
              'p': AnswerCheck(correct: false, credit: 0, correctIndex: 2),
              'o': AnswerCheck(
                  correct: false, credit: 0, correctOrder: ['我', '去'], alsoOrders: ['去我也']),
              'n': AnswerCheck(correct: false, credit: 0, noKey: true),
            },
          ),
          reopened: true,
          onDone: () {},
        ),
      );
      final prompt = tester.widget<Text>(find.text('1. $long'));
      expect(prompt.maxLines, isNull);
      expect(find.text('${l.reviewYourAnswerPicture}: B'), findsOneWidget);
      expect(find.text('${l.reviewRightAnswerPicture}: C'), findsOneWidget);
      final urls = [
        for (final i in tester.widgetList<Image>(find.byType(Image)))
          if (i.image case final NetworkImage n) n.url,
      ];
      expect(urls, ['https://x/b.png', 'https://x/c.png']);
      expect(find.text(l.reviewAlsoRight('去我也')), findsOneWidget);
      expect(find.text(l.reviewNoKey), findsOneWidget);
      expect(find.text(l.playReviewWrongOnly(2)), findsOneWidget, reason: 'no key is not wrong');
    });

    testWidgets("the teacher's marks, comment and corrected text", (tester) async {
      final l = await _show(
        tester,
        ExerciseResultView(
          data: _data(
            questions: const [_essay],
            answers: const {'e': PlayAnswer.text('我很好')},
            review: const {
              'e': AnswerCheck(
                correct: false,
                credit: 0.75,
                maxPoints: 10,
                marking: ReviewMarking(
                  marked: true,
                  points: 7.5,
                  rubric: {'grammar': 30, 'vocabulary': 20, 'content': 25},
                  comment: 'Watch the word order.',
                  correction: '我很好。',
                  markedByName: 'Lin',
                ),
              ),
            },
            score: 75,
          ),
          reopened: true,
          onDone: () {},
        ),
      );
      expect(find.text(l.testsMarkedPoints('7.5', '10')), findsOneWidget);
      expect(find.text('Grammar 30/40 · Vocabulary 20/30 · Content 25/30'), findsOneWidget);
      expect(find.text('Watch the word order.'), findsOneWidget);
      expect(find.text('我很好。'), findsOneWidget);
      expect(find.text(l.reviewMarkedBy('Lin')), findsOneWidget);
      expect(find.text(l.reviewHalfRight), findsNothing);
    });

    testWidgets('words: the app language first, a speaker only with a voice', (tester) async {
      final data = _data(words: const {
        'c': [ReviewWord(hanzi: '爱', pinyin: 'ài', indonesian: 'cinta', english: 'to love')],
      });
      final voice = _Voice(true);
      var l = await _show(tester,
          ExerciseResultView(data: data, reopened: true, onDone: () {}, voice: voice));
      expect(find.text('to love / cinta'), findsNothing, reason: 'folded');
      await tester.tap(find.text(l.reviewWords(1)));
      await tester.pumpAndSettle();
      expect(find.text('to love / cinta'), findsOneWidget);
      await tester.tap(find.byTooltip(l.quizHearWord));
      expect(voice.said, ['爱']);

      await tester.pumpWidget(const SizedBox());
      l = await _show(
          tester, ExerciseResultView(data: data, reopened: true, onDone: () {}, voice: _Voice(false)),
          lang: 'id');
      await tester.tap(find.text(l.reviewWords(1)));
      await tester.pumpAndSettle();
      expect(find.text('cinta / to love'), findsOneWidget);
      expect(find.byTooltip(l.quizHearWord), findsNothing);
    });
  });

  group('recordings', () {
    PlayQuestion q(String id, {String part = '', String clip = '', String skill = 'listening'}) =>
        PlayQuestion(
            id: id,
            type: ExerciseType.multipleChoice,
            prompt: id,
            options: const ['x', 'y'],
            skill: skill,
            sectionAudioUrl: part,
            audioUrl: clip);

    test('one part per recording, its script with it, reading apart', () {
      final parts = ReviewRecordings.of([
        q('a', part: 'https://1'),
        q('b', part: 'https://1'),
        q('r', skill: 'reading'),
        q('c', part: 'https://2'),
        q('d', clip: 'https://d'),
        q('e', clip: 'https://e'),
        q('f', skill: 'reading'),
      ], const [
        ReviewTranscript(questionId: 'b', audioUrl: 'https://1', text: 'one'),
        ReviewTranscript(questionId: 'd', audioUrl: 'https://d', text: 'clips'),
      ]);
      expect(parts[0]!.script, 'one', reason: 'found by the recording');
      expect(parts[1], same(parts[0]));
      expect(parts[2], isNull);
      expect(parts[3]!.audioUrl, 'https://2');
      expect(parts[3]!.script, '');
      expect(parts[4]!.audioUrl, '', reason: 'each question plays its own clip');
      expect(parts[4]!.script, 'clips');
      expect(parts[5], same(parts[4]));
      expect(parts[6], isNull);
    });

    testWidgets('shown once, also when its first question is hidden; the script is folded', (tester) async {
      final player = _Player();
      final l = await _show(
        tester,
        ExerciseResultView(
          data: _data(
            questions: [q('a', part: 'https://1'), q('b', part: 'https://1')],
            answers: const {'a': PlayAnswer.index(0), 'b': PlayAnswer.index(0)},
            review: const {'a': _right, 'b': _wrong},
            transcripts: const [ReviewTranscript(questionId: 'a', audioUrl: 'https://1', text: '你好')],
          ),
          reopened: true,
          onDone: () {},
          audio: ReviewAudio(newPlayer: () => player),
        ),
      );
      expect(find.byType(ReviewAudioBar), findsOneWidget);
      expect(find.text('你好'), findsNothing);
      await tester.tap(find.text(l.playReviewWrongOnly(1)));
      await tester.pumpAndSettle();
      expect(find.byType(ReviewTile), findsOneWidget);
      expect(find.byType(ReviewAudioBar), findsOneWidget);
      await tester.tap(find.text(l.reviewScript));
      await tester.pumpAndSettle();
      expect(find.text('你好'), findsOneWidget);

      expect(player.urls, isEmpty, reason: 'nothing loads before Play');
      await tester.tap(find.byTooltip(l.a11yPlay));
      await tester.pumpAndSettle();
      expect(player.urls, ['https://1']);
      expect(player.playing, isTrue);
      await tester.tap(find.byTooltip(l.reviewAudioForward));
      await tester.tap(find.byTooltip(l.reviewAudioForward));
      await tester.tap(find.byTooltip(l.reviewAudioBack));
      expect(player.position, const Duration(seconds: 6));
      await tester.tap(find.text('1x'));
      await tester.pumpAndSettle();
      expect(find.text('0.75x'), findsOneWidget);
      await tester.tap(find.byTooltip(l.a11yPause));
      await tester.pumpAndSettle();
      expect(player.playing, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(player.calls.last, 'dispose');
    });

    test('one silent second try, then failed; Try again and another recording work', () async {
      final player = _Player(failures: 1);
      final audio = ReviewAudio(newPlayer: () => player);
      await audio.toggle('https://1');
      expect(player.urls, ['https://1', 'https://1']);
      expect(audio.failed, isFalse);
      expect(player.playing, isTrue);

      player.failures = 2;
      await audio.toggle('https://2');
      expect(audio.failed, isTrue);
      expect(audio.loading, isFalse);
      expect(player.playing, isFalse);
      await audio.toggle('https://2');
      expect(audio.failed, isFalse);
      expect(player.playing, isTrue);

      await audio.seekBy(const Duration(seconds: -5));
      expect(player.position, Duration.zero);
      await audio.seekTo(const Duration(seconds: 90));
      expect(player.position, const Duration(seconds: 60));
      player.processingState = ProcessingState.completed;
      player.calls.clear();
      await audio.toggle('https://2');
      expect(player.calls, ['pause', 'seek 0', 'play'],
          reason: 'played to the end: from the start, and it really plays');
      player.calls.clear();
      await audio.seekBy(const Duration(seconds: -5));
      expect(player.calls, ['pause', 'seek 0']);
      audio.dispose();
    });

    Future<AppLocalizations> showBar(WidgetTester tester, ReviewAudio audio) => _show(
          tester,
          Column(children: [ReviewAudioBar(audio: audio, url: 'https://1', label: 'Recording')]),
        );

    for (final silent in [false, true]) {
      testWidgets(
          'a phone that does not start it asks for one more tap '
          '(${silent ? 'no error' : 'refused'})', (tester) async {
        final player = _Player()
          ..stuck = silent
          ..refusal = silent ? null : Exception('NotAllowedError');
        final audio = ReviewAudio(newPlayer: () => player);
        final l = await showBar(tester, audio);
        await tester.tap(find.byTooltip(l.a11yPlay));
        await tester.pump();
        await tester.pump(silent ? const Duration(seconds: 3) : Duration.zero);
        await tester.pump();
        expect(find.text(l.testsRecordingNeedsTap), findsOneWidget);
        expect(player.playing, isFalse);

        player.stuck = false;
        await tester.tap(find.text(l.testsStartRecording));
        await tester.pump(const Duration(seconds: 4));
        expect(find.text(l.testsRecordingNeedsTap), findsNothing);
        expect(player.playing, isTrue);
        expect(player.urls, hasLength(1), reason: 'it was loaded already');
        audio.dispose();
      });
    }

    testWidgets('no such line when it plays, or when the student paused it', (tester) async {
      final player = _Player();
      final audio = ReviewAudio(newPlayer: () => player);
      final l = await showBar(tester, audio);
      await tester.tap(find.byTooltip(l.a11yPlay));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text(l.testsRecordingNeedsTap), findsNothing);
      expect(player.playing, isTrue);

      player.stuck = true;
      await audio.toggle('https://2');
      await audio.toggle('https://2');
      await tester.pump(const Duration(seconds: 4));
      expect(audio.needsTap, isFalse);
      audio.dispose();
    });
  });

  group('page', () {
    const student = AppUser(uid: 'u1', email: '', name: 'Ani', role: 'student');
    const parent = AppUser(uid: 'p1', email: '', name: 'Budi', role: 'parent');

    Future<AppLocalizations> open(WidgetTester tester, _Source source, AppUser user) async {
      tester.view.physicalSize = const Size(420, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ChangeNotifierProvider<AuthService>.value(
        value: _Auth(user),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ExerciseReviewPage(resultId: 'r1', source: source),
        ),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      return AppLocalizations.of(tester.element(find.byType(ExerciseReviewPage)));
    }

    testWidgets('failed, Try again, then the student sees it with the practice buttons', (tester) async {
      final source = _Source([Exception('No connection'), _data()]);
      final l = await open(tester, source, student);
      expect(find.text(l.reviewLoadFailed), findsOneWidget);
      expect(find.text('No connection'), findsOneWidget);
      await tester.tap(find.text(l.exercisePlayTryAgain));
      await tester.pumpAndSettle();
      expect(source.asked, 2);
      expect(find.text(l.exercisePlayYourAnswer('A1')), findsOneWidget);
      expect(find.text(l.reviewPractiseWrong(1)), findsOneWidget);
      expect(find.text(l.exercisePlayTryAgain), findsOneWidget);
    });

    testWidgets('a parent reads it without the practice buttons', (tester) async {
      final l = await open(tester, _Source([_data()]), parent);
      expect(find.text(l.reviewAnswerOf('A1')), findsOneWidget);
      expect(find.text(l.reviewPractiseWrong(1)), findsNothing);
      expect(find.text(l.exercisePlayTryAgain), findsNothing);
    });
  });

  // Owner 2026-12-22: a try-out in a preview goes to no teacher.
  testWidgets('a try-out shows only what the app marked', (tester) async {
    Future<void> pump(ExerciseReviewData data) => tester.pumpWidget(MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ExerciseResultView(data: data, saved: false, onDone: () {}, voice: _Voice(false), audio: ReviewAudio(newPlayer: _Player.new)),
          ),
        ));
    const waiting = AnswerCheck(correct: false, credit: 0, needsMarking: true, maxPoints: 10);
    await pump(_data(
      questions: const [_choice, _essay],
      review: const {'c': _right, 'e': waiting},
      score: 9,
      pending: true,
      open: 1,
    ));
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('1 of 1 correct'), findsOneWidget);
    expect(find.textContaining('Your teacher will mark'), findsNothing);
    expect(find.textContaining('score can still change'), findsNothing);

    // Only writing: no score at all.
    await pump(_data(
      questions: const [_essay],
      review: const {'e': waiting},
      pending: true,
      open: 1,
    ));
    expect(find.text('0%'), findsNothing);
    expect(find.text('Preview: this result is not saved.'), findsOneWidget);
    expect(find.textContaining('Your teacher will mark'), findsNothing);
  });
}
