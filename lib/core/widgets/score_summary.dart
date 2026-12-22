import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';

/// Figma-aligned quiz / exercise completion summary.
class ScoreSummary extends StatelessWidget {
  const ScoreSummary({
    super.key,
    required this.scorePercent,
    required this.correctCount,
    required this.totalCount,
    required this.primaryLabel,
    this.onPrimaryPressed,
    this.loading = false,
    this.subtitle,
    this.timeLabel,
    this.details = const [],
    this.actions = const [],
    this.waitingTitle,
    this.countsLabel,
    this.message,
  });

  final int scorePercent;
  final int correctCount;
  final int totalCount;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final bool loading;
  final String? subtitle;

  /// Time taken, e.g. "04:32"; shown under the correct count.
  final String? timeLabel;

  /// Widgets shown between the score card and the button (the review).
  final List<Widget> details;

  /// Buttons right under the score card, so a long review need not be
  /// scrolled to the end (owner 2026-12-18).
  final List<Widget> actions;

  /// The score is not final yet (owner 2026-12-22): this line, in amber,
  /// takes the place of the percentage.
  final String? waitingTitle;

  /// In place of "12 of 20 correct"; empty = no line.
  final String? countsLabel;

  /// A sentence about the result under the figures; null = none.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final waiting = waitingTitle != null;
    final passed = !waiting && scorePercent >= 70;
    final color = waiting
        ? AppColors.chipAmberFg
        : passed
            ? AppColors.success
            : AppColors.teal;
    final counts = countsLabel ?? l.scoreSummaryCorrectOf(correctCount, totalCount);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: details.isEmpty ? 420 : 640),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        waiting
                            ? Icons.hourglass_top
                            : passed
                                ? Icons.emoji_events_outlined
                                : Icons.school_outlined,
                        color: color,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (waiting)
                      Text(
                        waitingTitle!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                      )
                    else
                      Text(
                        '$scorePercent%',
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                      ),
                    if (counts.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        counts,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 15,
                        ),
                      ),
                    ],
                    if (timeLabel != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined,
                              size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            timeLabel!,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    if (message != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: passed ? AppColors.success : AppColors.navy,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: actions,
                ),
              ],
              for (final detail in details) ...[
                const SizedBox(height: 12),
                detail,
              ],
              const SizedBox(height: 24),
              if (loading)
                const CircularProgressIndicator()
              else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onPrimaryPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: Text(primaryLabel),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
