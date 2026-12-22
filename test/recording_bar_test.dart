// Owner 2026-12-22: the recording of an exercise can be loaded again, moved
// and slowed down.
import 'dart:async';

import 'package:chinese_tracker/features/student/widgets/recording_bar.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

class _FakePlayer implements AudioPlayer {
  final loaded = <String>[];
  final seeks = <Duration>[];

  /// play, pause and seek in their order.
  final calls = <String>[];

  /// The next loads that fail.
  int failures = 0;
  Completer<void>? gate;

  @override
  Duration position = const Duration(seconds: 3);
  @override
  Duration? duration = const Duration(seconds: 60);
  @override
  double speed = 1;
  @override
  bool playing = false;
  @override
  ProcessingState processingState = ProcessingState.ready;
  final _speeds = StreamController<double>.broadcast();

  @override
  Future<Duration?> setUrl(String url,
      {Map<String, String>? headers,
      Duration? initialPosition,
      bool preload = true,
      dynamic tag}) async {
    loaded.add(url);
    await gate?.future;
    if (failures > 0) {
      failures--;
      throw Exception('no network');
    }
    return duration;
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async {
    playing = false;
    calls.add('pause');
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(position!);
    calls.add('seek');
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
    _speeds.add(speed);
  }

  @override
  Stream<double> get speedStream => _speeds.stream;
  @override
  Stream<Duration> get positionStream => Stream.value(position);
  @override
  Stream<PlayerState> get playerStateStream =>
      Stream.value(PlayerState(playing, processingState));
  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('the part recording is loaded once and left alone across its questions', () async {
    final player = _FakePlayer();
    final r = PlayRecording(player);
    final first = r.show('part1.mp3');
    unawaited(r.show('part1.mp3')); // still loading
    await first;
    await r.show('part1.mp3');
    expect(player.loaded, ['part1.mp3']);
    expect(r.state, RecordingState.ready);
    await r.show('');
    expect(r.state, RecordingState.none);
    await r.show('part1.mp3');
    expect(player.loaded, hasLength(2));
  });

  test('one silent second try, then failed; the next question tries again', () async {
    final player = _FakePlayer()..failures = 1;
    final r = PlayRecording(player);
    await r.show('a.mp3');
    expect(r.state, RecordingState.ready);
    expect(player.loaded, hasLength(2));

    player.failures = 2;
    await r.show('b.mp3');
    expect(r.state, RecordingState.failed);
    await r.show('b.mp3');
    expect(r.state, RecordingState.ready);
  });

  test('a recording asked for later wins', () async {
    final player = _FakePlayer()..gate = Completer<void>();
    final r = PlayRecording(player);
    final slow = r.show('a.mp3');
    await pumpEventQueue();
    final next = r.show('b.mp3');
    await pumpEventQueue();
    player.failures = 1; // the first one is interrupted
    player.gate!.complete();
    await Future.wait([slow, next]);
    expect(r.state, RecordingState.ready);
    expect(player.loaded.where((u) => u == 'a.mp3'), hasLength(1));
  });

  Future<PlayRecording> show(WidgetTester tester, _FakePlayer player,
      {bool practice = true}) async {
    final r = PlayRecording(player);
    await r.show('a.mp3');
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          child: SizedBox(
            width: 340,
            child: RecordingBar(recording: r, label: 'Recording', practice: practice),
          ),
        ),
      ),
    ));
    await tester.pump();
    return r;
  }

  testWidgets('practice: back, forward, a place to drag to, slower', (tester) async {
    final player = _FakePlayer();
    await show(tester, player);
    await tester.tap(find.byTooltip('Back 5 seconds'));
    await tester.tap(find.byTooltip('Forward 5 seconds'));
    expect(player.seeks, [Duration.zero, const Duration(seconds: 8)]);
    player.position = const Duration(seconds: 58);
    await tester.tap(find.byTooltip('Forward 5 seconds'));
    expect(player.seeks.last, const Duration(seconds: 60));

    await tester.tap(find.byType(Slider));
    await tester.pump();
    expect(player.seeks.last.inSeconds, inInclusiveRange(25, 35));

    await tester.tap(find.text('1x'));
    await tester.pump();
    expect(player.speed, 0.75);
    await tester.tap(find.text('0.75x'));
    await tester.pump();
    expect(player.speed, 1);
  });

  // A browser: after the end `playing` stays true, the sound has stopped, and
  // play() does nothing until pause() was called.
  testWidgets('played to its end: every way to move it pauses it first', (tester) async {
    final player = _FakePlayer();
    void ended() {
      player
        ..playing = true
        ..processingState = ProcessingState.completed
        ..calls.clear();
    }

    ended();
    await show(tester, player);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(player.calls, ['pause', 'seek', 'play']);

    for (final control in [
      find.byTooltip('Back 5 seconds'),
      find.byTooltip('Forward 5 seconds'),
      find.byTooltip('Play from the start'),
      find.byType(Slider),
    ]) {
      ended();
      await tester.tap(control);
      await tester.pump();
      expect(player.calls, ['pause', 'seek'], reason: '$control');
    }

    ended();
    player.processingState = ProcessingState.ready;
    await tester.tap(find.byTooltip('Back 5 seconds'));
    await tester.pump();
    expect(player.calls, ['seek'], reason: 'moving while it plays goes on playing');
  });

  testWidgets('an exam keeps play and start over only', (tester) async {
    await show(tester, _FakePlayer(), practice: false);
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.byTooltip('Play from the start'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(find.byTooltip('Back 5 seconds'), findsNothing);
    expect(find.text('1x'), findsNothing);
  });

  testWidgets('a failed load says so and can be tried again', (tester) async {
    final player = _FakePlayer()..failures = 2;
    await show(tester, player);
    expect(find.text('The recording did not load.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('The recording did not load.'), findsNothing);
    expect(find.byTooltip('Play'), findsOneWidget);
  });
}
