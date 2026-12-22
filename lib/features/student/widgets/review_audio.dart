import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import 'recording_bar.dart' show seekPlayer;

/// The recordings of a review (owner 2026-12-22): one player for the whole
/// page, so starting one recording stops the other. Nothing is downloaded
/// before the first tap on Play.
class ReviewAudio extends ChangeNotifier {
  ReviewAudio({AudioPlayer Function()? newPlayer})
      : _newPlayer = newPlayer ?? AudioPlayer.new;

  final AudioPlayer Function() _newPlayer;
  AudioPlayer? _player;
  AudioPlayer? get player => _player;

  /// The recording the player holds; '' before the first tap.
  String url = '';
  bool loading = false;
  bool failed = false;

  /// The device did not start the recording after it loaded (iPhone Safari
  /// wants play() right after a tap): the next tap starts it.
  bool needsTap = false;
  Timer? _startCheck;
  double speed = 1;
  bool _disposed = false;

  static const step = Duration(seconds: 5);

  /// Play / pause. Another recording than the current one is loaded first.
  Future<void> toggle(String to) async {
    _startCheck?.cancel();
    if (needsTap) {
      needsTap = false;
      notifyListeners();
    }
    final p = _player;
    if (p == null || to != url || failed) return _open(to);
    if (p.playing && p.processingState != ProcessingState.completed) {
      return p.pause();
    }
    if (p.processingState == ProcessingState.completed) {
      await seekPlayer(p, Duration.zero);
    }
    _start(p);
  }

  /// Another page opens over the review.
  void pause() {
    _startCheck?.cancel();
    final p = _player;
    if (p != null && p.playing) unawaited(p.pause());
  }

  Future<void> _open(String to) async {
    final p = _player ??= _newPlayer();
    url = to;
    failed = false;
    loading = true;
    notifyListeners();
    // One silent second try: a dropped connection is often back at once.
    for (var tryNo = 0; tryNo < 2; tryNo++) {
      try {
        await p.setUrl(to);
        if (_disposed || url != to) return;
        loading = false;
        notifyListeners();
        _start(p);
        _checkStarted(p);
        return;
      } catch (e) {
        debugPrint('review audio: $e');
        if (_disposed || url != to) return;
      }
    }
    unawaited(p.pause());
    loading = false;
    failed = true;
    notifyListeners();
  }

  void _start(AudioPlayer p) {
    final started = url;
    unawaited(p.play().catchError((Object e) {
      debugPrint('review audio play: $e');
      if (url == started) _askForTap(p);
    }));
  }

  /// The refusal is not always an error: 3 s after the load the recording
  /// must have moved.
  void _checkStarted(AudioPlayer p) {
    _startCheck?.cancel();
    _startCheck = Timer(const Duration(seconds: 3), () {
      if (p.processingState != ProcessingState.completed &&
          p.position < const Duration(milliseconds: 500)) {
        _askForTap(p);
      }
    });
  }

  /// Back to Play, with a line that asks for one more tap. Not when the
  /// student paused it in the meantime.
  void _askForTap(AudioPlayer p) {
    if (_disposed || !p.playing) return;
    _startCheck?.cancel();
    unawaited(p.pause());
    needsTap = true;
    notifyListeners();
  }

  Future<void> seekTo(Duration to) async {
    final p = _player;
    if (p == null) return;
    _startCheck?.cancel();
    final end = p.duration ?? to;
    await seekPlayer(p, to < Duration.zero ? Duration.zero : (to > end ? end : to));
  }

  Future<void> seekBy(Duration by) => seekTo((_player?.position ?? Duration.zero) + by);

  Future<void> toggleSpeed() async {
    speed = speed == 1 ? 0.75 : 1;
    notifyListeners();
    await _player?.setSpeed(speed);
  }

  @override
  void dispose() {
    _disposed = true;
    _startCheck?.cancel();
    unawaited(_player?.dispose());
    super.dispose();
  }
}

/// One recording on the review: Play and its name; once it is the one
/// playing also the place, 5 seconds back and forward, and a slower speed.
class ReviewAudioBar extends StatelessWidget {
  const ReviewAudioBar({
    super.key,
    required this.audio,
    required this.url,
    required this.label,
  });

  final ReviewAudio audio;
  final String url;
  final String label;

  static String _clock(Duration? d) {
    if (d == null) return '--:--';
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: audio,
        builder: (context, _) {
          final p = audio.player;
          final open = p != null && audio.url == url;
          final active = open && !audio.loading && !audio.failed;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (active)
                    StreamBuilder<PlayerState>(
                      stream: p.playerStateStream,
                      builder: (context, snap) => _button(
                        context,
                        playing: snap.data?.playing == true &&
                            snap.data?.processingState != ProcessingState.completed,
                      ),
                    )
                  else
                    _button(context, playing: false, loading: open && audio.loading),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                    ),
                  ),
                ],
              ),
              if (open && audio.failed)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.l10n.reviewAudioFailed, style: TextStyle(color: AppColors.error)),
                    TextButton(
                      onPressed: () => audio.toggle(url),
                      child: Text(context.l10n.exercisePlayTryAgain),
                    ),
                  ],
                ),
              if (active && audio.needsTap)
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.l10n.testsRecordingNeedsTap,
                      style: TextStyle(color: AppColors.chipAmberFg),
                    ),
                    TextButton(
                      onPressed: () => audio.toggle(url),
                      child: Text(context.l10n.testsStartRecording),
                    ),
                  ],
                ),
              if (active) _controls(context, p),
            ],
          );
        },
      );

  Widget _button(BuildContext context, {required bool playing, bool loading = false}) =>
      IconButton.filled(
        tooltip: playing ? context.l10n.a11yPause : context.l10n.a11yPlay,
        onPressed: loading ? null : () => audio.toggle(url),
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(playing ? Icons.pause : Icons.play_arrow),
      );

  Widget _controls(BuildContext context, AudioPlayer p) {
    final l = context.l10n;
    return StreamBuilder<Duration>(
      stream: p.positionStream,
      builder: (context, snap) {
        final at = snap.data ?? p.position;
        final total = p.duration;
        return Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _SeekSlider(at: at, total: total, onSeek: audio.seekTo),
            Text(
              '${_clock(at)} / ${_clock(total)}',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: l.reviewAudioBack,
              onPressed: () => audio.seekBy(-ReviewAudio.step),
              icon: const Icon(Icons.replay_5),
            ),
            IconButton(
              tooltip: l.reviewAudioForward,
              onPressed: () => audio.seekBy(ReviewAudio.step),
              icon: const Icon(Icons.forward_5),
            ),
            Tooltip(
              message: l.reviewAudioSpeed,
              child: TextButton(
                onPressed: audio.toggleSpeed,
                child: Text(audio.speed == 1 ? '1x' : '0.75x'),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The slider keeps its own place while a finger is on it; the recording
/// jumps when it is let go.
class _SeekSlider extends StatefulWidget {
  const _SeekSlider({required this.at, required this.total, required this.onSeek});

  final Duration at;
  final Duration? total;
  final ValueChanged<Duration> onSeek;

  @override
  State<_SeekSlider> createState() => _SeekSliderState();
}

class _SeekSliderState extends State<_SeekSlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final max = (widget.total ?? Duration.zero).inMilliseconds.toDouble();
    final value = _drag ?? widget.at.inMilliseconds.toDouble();
    return Slider(
      max: max > 0 ? max : 1,
      value: value.clamp(0, max > 0 ? max : 1).toDouble(),
      semanticFormatterCallback: (v) =>
          ReviewAudioBar._clock(Duration(milliseconds: v.round())),
      onChanged: max > 0 ? (v) => setState(() => _drag = v) : null,
      onChangeEnd: (v) {
        setState(() => _drag = null);
        widget.onSeek(Duration(milliseconds: v.round()));
      },
    );
  }
}
