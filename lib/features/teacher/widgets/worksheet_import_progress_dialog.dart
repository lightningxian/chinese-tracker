import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import '../../../models/worksheet_import_stage.dart';

/// Modal progress while a worksheet is uploaded and processed.
///
/// Shows the stage, what is happening right now, the time elapsed and a rough
/// "time left" so a slow scan (OCR, first-time downloads) never looks stuck.
class WorksheetImportProgressDialog extends StatefulWidget {
  const WorksheetImportProgressDialog({
    super.key,
    required this.fileName,
    required this.progress,
  });

  final String fileName;
  final ValueListenable<WorksheetImportStage> progress;

  @override
  State<WorksheetImportProgressDialog> createState() =>
      _WorksheetImportProgressDialogState();
}

class _WorksheetImportProgressDialogState
    extends State<WorksheetImportProgressDialog> {
  final _stopwatch = Stopwatch()..start();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<WorksheetImportStage>(
      valueListenable: widget.progress,
      builder: (context, stage, _) => _buildDialog(stage),
    );
  }

  static String _stageLabel(AppLocalizations l, WorksheetImportStage stage) =>
      switch (stage.stepIndex) {
        0 => l.worksheetStagePreparing,
        1 => l.worksheetStageReading,
        2 => l.worksheetStageDetecting,
        _ => l.worksheetStageDone,
      };

  Widget _buildDialog(WorksheetImportStage stage) {
    final l = context.l10n;
    final steps = [
      l.worksheetStepPrepare,
      l.worksheetStepRead,
      l.worksheetStepDetect,
    ];
    final activeStep = stage.stepIndex.clamp(0, steps.length - 1);
    final fraction = stage.progress.clamp(0.0, 1.0);
    final elapsed = _stopwatch.elapsed;
    final timing = _timingLine(l, fraction, elapsed);

    // Owner 2026-12-21: compact (it spread over the whole width). One line
    // for what happens now, the steps in one row, the note small.
    final detail = stage.detail?.isNotEmpty == true ? stage.detail! : _stageLabel(l, stage);
    final small = TextStyle(color: AppColors.textSecondary, fontSize: 12);
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      title: Row(
        children: [
          Icon(Icons.insert_drive_file_outlined, color: AppColors.teal, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.fileName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      // A fixed width (a phone narrows it): wide enough for the steps in
      // one row, never the whole screen.
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              detail,
              style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                backgroundColor: AppColors.border,
                color: AppColors.teal,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(timing, style: small)),
                Text('${(fraction * 100).round()}%', style: small),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (var index = 0; index < steps.length; index++)
                  _Step(
                    label: steps[index],
                    done: index < activeStep,
                    active: index == activeStep,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(l.worksheetTimingNote, style: small.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  /// "Elapsed 0:14 · about 20 s left". The estimate assumes the remaining
  /// work runs at the average speed so far, so it is only shown once there is
  /// enough progress to go on.
  static String _timingLine(
    AppLocalizations l,
    double fraction,
    Duration elapsed,
  ) {
    final buffer = StringBuffer(l.worksheetElapsed(_clock(elapsed)));
    if (fraction >= 0.995) return buffer.toString();
    if (elapsed.inSeconds < 3 || fraction < 0.12) {
      buffer.write(' · ${l.worksheetEstimating}');
      return buffer.toString();
    }
    final remaining = elapsed.inMilliseconds * (1 - fraction) / fraction;
    final seconds = (remaining / 1000).ceil();
    if (seconds <= 5) {
      buffer.write(' · ${l.worksheetAlmostDone}');
    } else if (seconds < 60) {
      buffer
          .write(' · ${l.worksheetAboutSecondsLeft(((seconds + 4) ~/ 5) * 5)}');
    } else if (seconds < 180) {
      buffer.write(' · ${l.worksheetAboutMinutesLeft((seconds / 60).ceil())}');
    } else {
      buffer.write(' · ${l.worksheetFewMinutesLeft}');
    }
    return buffer.toString();
  }

  static String _clock(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.done, required this.active});

  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = done
        ? AppColors.success
        : active
            ? AppColors.teal
            : AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          done
              ? Icons.check_circle
              : active
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
          size: 15,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}

Future<void> showWorksheetImportProgress({
  required BuildContext context,
  required String fileName,
  required ValueNotifier<WorksheetImportStage> progress,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => WorksheetImportProgressDialog(
      fileName: fileName,
      progress: progress,
    ),
  );
}
