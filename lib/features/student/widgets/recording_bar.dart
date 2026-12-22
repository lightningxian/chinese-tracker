import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/exercise_utils.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/l10n.dart';

/// Moves [player] to [to]. A recording that played to its end still counts as
/// playing, and in a browser the next play() then does nothing: it is paused
/// first.
Future<void> seekPlayer(AudioPlayer player, Duration to) async {
  if (player.processingState == ProcessingState.completed) await player.pause();
  await player.seek(to);
}

enum RecordingState { none, loading, ready, failed }

/// One player and the recording it holds. A recording counts as loaded only
/// after it loaded (2026-12-22): a failed one is tried once more by itself,
/// then the bar offers Try again, and the next question of the same part
/// tries it too.
class PlayRecording extends ChangeNotifier {
  PlayRecording(this.player);

  final AudioPlayer player;
  String _url = '';
  RecordingState state = RecordingState.none;
  int _request = 0;
  bool _disposed = false;

  /// Points the player at [url] ('' = stop). The same recording is left
  /// alone while it loads or plays, so a part's recording goes on across its
  /// questions.
  Future<void> show(String url) async {
    if (url == _url && state != RecordingState.failed) return;
    _url = url;
    final request = ++_request;
    _set(url.isEmpty ? RecordingState.none : RecordingState.loading);
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await player.stop();
        if (request != _request || _disposed) return;
        if (url.isNotEmpty) await player.setUrl(url);
        if (request == _request && url.isNotEmpty) _set(RecordingState.ready);
        return;
      } catch (e) {
        debugPrint('exercise audio: $e');
        // Another recording was asked for in the meantime.
        if (request != _request || _disposed) return;
      }
    }
    if (url.isNotEmpty) _set(RecordingState.failed);
  }

  Future<void> retry() => show(_url);

  void _set(RecordingState value) {
    state = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    player.dispose();
    super.dispose();
  }
}

/// One recording: play, pause, from the start. In practice ([practice]) also
/// 5 seconds back and forward, a position to drag and a slower speed; an
/// exam keeps the plain controls.
class RecordingBar extends StatelessWidget {
  const RecordingBar({
    super.key,
    required this.recording,
    required this.label,
    this.practice = true,
  });

  final PlayRecording recording;
  final String label;
  final bool practice;

  AudioPlayer get _player => recording.player;

  static const _step = Duration(seconds: 5);
  static const _slow = 0.75;

  static String _clock(Duration? d) =>
      d == null ? '--:--' : ExerciseUtils.formatClock(d.inSeconds);

  Future<void> _move(Duration by) {
    final end = _player.duration ?? Duration.zero;
    final to = _player.position + by;
    return seekPlayer(
        _player,
        to.isNegative
            ? Duration.zero
            : to > end
                ? end
                : to);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: ListenableBuilder(
        listenable: recording,
        builder: (context, _) {
          if (recording.state == RecordingState.failed) {
            return Row(
              children: [
                Icon(Icons.error_outline, color: AppColors.error),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.playAudioFailed,
                    style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: recording.retry,
                  child: Text(l.exercisePlayTryAgain),
                ),
              ],
            );
          }
          final ready = recording.state == RecordingState.ready;
          return StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snap) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _mainRow(l, snap.data),
                if (practice) _practiceRow(l, ready),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _mainRow(AppLocalizations l, PlayerState? state) {
    final completed = state?.processingState == ProcessingState.completed;
    final playing = state?.playing == true && !completed;
    final loading = recording.state == RecordingState.loading ||
        state?.processingState == ProcessingState.loading ||
        state?.processingState == ProcessingState.buffering;
    return Row(
      children: [
        IconButton.filled(
          tooltip: playing ? l.a11yPause : l.a11yPlay,
          onPressed: loading
              ? null
              : () async {
                  if (playing) return _player.pause();
                  if (completed) await seekPlayer(_player, Duration.zero);
                  await _player.play();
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
                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
              ),
              StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, pos) => Text(
                  '${_clock(pos.data)} / ${_clock(_player.duration)}',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: l.playAudioRestart,
          onPressed: () => seekPlayer(_player, Duration.zero),
          icon: const Icon(Icons.replay),
        ),
      ],
    );
  }

  Widget _practiceRow(AppLocalizations l, bool ready) => Row(
        children: [
          IconButton(
            tooltip: l.playAudioBack5,
            onPressed: ready ? () => _move(-_step) : null,
            icon: const Icon(Icons.replay_5),
          ),
          Expanded(child: _SeekSlider(player: _player, enabled: ready)),
          IconButton(
            tooltip: l.playAudioForward5,
            onPressed: ready ? () => _move(_step) : null,
            icon: const Icon(Icons.forward_5),
          ),
          StreamBuilder<double>(
            stream: _player.speedStream,
            builder: (context, snap) {
              final slow = (snap.data ?? _player.speed) < 1;
              return Tooltip(
                message: l.playAudioSpeed,
                child: TextButton(
                  onPressed: () => _player.setSpeed(slow ? 1 : _slow),
                  child: Text(slow ? '0.75x' : '1x'),
                ),
              );
            },
          ),
        ],
      );
}

/// The position, to drag; the recording moves when the finger lets go.
class _SeekSlider extends StatefulWidget {
  const _SeekSlider({required this.player, required this.enabled});

  final AudioPlayer player;
  final bool enabled;

  @override
  State<_SeekSlider> createState() => _SeekSliderState();
}

class _SeekSliderState extends State<_SeekSlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, pos) {
        final end = (player.duration ?? Duration.zero).inMilliseconds.toDouble();
        final at = (pos.data ?? player.position).inMilliseconds.toDouble();
        return Semantics(
          label: context.l10n.playAudioPosition,
          child: Slider(
            max: end > 0 ? end : 1,
            value: (_drag ?? at).clamp(0, end > 0 ? end : 1).toDouble(),
            semanticFormatterCallback: (v) =>
                ExerciseUtils.formatClock(v ~/ 1000),
            onChanged: widget.enabled && end > 0
                ? (v) => setState(() => _drag = v)
                : null,
            onChangeEnd: (v) async {
              await seekPlayer(player, Duration(milliseconds: v.round()));
              if (mounted) setState(() => _drag = null);
            },
          ),
        );
      },
    );
  }
}
