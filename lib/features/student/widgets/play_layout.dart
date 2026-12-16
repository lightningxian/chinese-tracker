import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import '../../../services/exercise_play_service.dart';
import 'question_answer_view.dart';

/// Owner 2026-12-04 ("everything is stretched on my monitor"): an exercise
/// or a test looks like a sheet of paper on a desk. On a wide screen the
/// question map sits in a rail on the left; a reading text, recording or
/// lesson text gets its own page beside the question; Back / Next stay at
/// the bottom. On a phone everything is one column with the map as a strip.
class PlayLayout extends StatelessWidget {
  const PlayLayout({
    super.key,
    required this.map,
    required this.main,
    required this.bottomBar,
    this.side = const [],
    this.top = const [],
    this.pinned = const [],
  });

  /// The [QuestionMap].
  final Widget map;

  /// Banners and the part heading, above everything.
  final List<Widget> top;

  /// What the question is about: passage, recording, lesson text button.
  final List<Widget> side;

  /// Stays in view above the scrolling question (a test's recording).
  final List<Widget> pinned;

  /// The question and its answers.
  final List<Widget> main;

  /// Back / Next / Submit.
  final Widget bottomBar;

  /// The paper column.
  static const paperWidth = 760.0;

  /// Two pages side by side (reading text and question).
  static const spreadWidth = 1240.0;

  /// From here the map has a rail and a text gets its own page.
  static const wideAt = 1100.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= wideAt;
      final spread = wide && side.isNotEmpty;
      Widget column(List<Widget> children, {double maxWidth = paperWidth}) =>
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                children: children,
              ),
            ),
          );

      final Widget content;
      if (spread) {
        content = Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: spreadWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ListView(
                    key: const PageStorageKey('play-side'),
                    padding: const EdgeInsets.fromLTRB(20, 20, 12, 28),
                    children: [...top, ...side],
                  ),
                ),
                VerticalDivider(width: 1, color: AppColors.border),
                Expanded(
                  child: ListView(
                    key: const PageStorageKey('play-main'),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    children: main,
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        content = column([...top, ...side, ...main]);
      }
      final Widget body = pinned.isEmpty
          ? content
          : Column(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth: spread ? spreadWidth : paperWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: pinned,
                      ),
                    ),
                  ),
                ),
                Expanded(child: content),
              ],
            );

      final bar = Material(
        color: AppColors.card,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: spread ? spreadWidth : paperWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                  child: bottomBar,
                ),
              ),
            ),
          ),
        ),
      );

      if (wide) {
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 232,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      border: Border(right: BorderSide(color: AppColors.border)),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: map,
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
            bar,
          ],
        );
      }
      return Column(
        children: [
          Material(
            color: AppColors.card,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: map,
            ),
          ),
          Expanded(child: body),
          bar,
        ],
      );
    });
  }
}

/// The numbered boxes of the questions: the one on show (dark), answered
/// (teal), marked to check again (orange flag). Tap one to go there. In the
/// rail ([rail]) with a title, a count and a legend; otherwise one strip.
class QuestionMap extends StatelessWidget {
  const QuestionMap({
    super.key,
    required this.count,
    required this.current,
    required this.isAnswered,
    required this.isFlagged,
    required this.onTap,
    required this.rail,
    this.showKeys = true,
  });

  final int count;
  final int current;
  final bool Function(int index) isAnswered;
  final bool Function(int index) isFlagged;
  final ValueChanged<int> onTap;
  final bool rail;

  /// The keyboard hint under the legend (rail only).
  final bool showKeys;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tiles = [
      for (var i = 0; i < count; i++)
        _MapTile(
          number: i + 1,
          current: i == current,
          answered: isAnswered(i),
          flagged: isFlagged(i),
          onTap: () => onTap(i),
        ),
    ];
    final answered = [for (var i = 0; i < count; i++) if (isAnswered(i)) i].length;
    if (!rail) {
      // Phones (owner 2026-12-16): how many are answered, before the strip.
      return Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Tooltip(
              message: l.exercisePlayAnsweredOf(answered, count),
              child: Text(
                '$answered/$count',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: answered == count ? AppColors.success : AppColors.textSecondary,
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  for (final t in tiles)
                    Padding(padding: const EdgeInsets.only(right: 6), child: t),
                ],
              ),
            ),
          ),
        ],
      );
    }
    final small = TextStyle(color: AppColors.textSecondary, fontSize: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.playQuestionsTitle,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 2),
        Text(l.exercisePlayAnsweredOf(answered, count), style: small),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: tiles),
        const SizedBox(height: 16),
        _Legend(
          swatch: const _MapTile(number: 1, current: false, answered: true, flagged: false, onTap: null),
          text: l.playLegendAnswered,
        ),
        _Legend(
          swatch: const _MapTile(number: 1, current: false, answered: false, flagged: true, onTap: null),
          text: l.playCheckAgain,
        ),
        if (showKeys) ...[
          const SizedBox(height: 12),
          Text(l.playKeysHint, style: small),
        ],
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.swatch, required this.text});

  final Widget swatch;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Transform.scale(scale: 0.7, child: swatch),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({
    required this.number,
    required this.current,
    required this.answered,
    required this.flagged,
    required this.onTap,
  });

  final int number;
  final bool current;
  final bool answered;
  final bool flagged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = current
        ? AppColors.navy
        : answered
            ? AppColors.teal.withValues(alpha: 0.16)
            : AppColors.card;
    final fg = current ? Colors.white : AppColors.navy;
    return Semantics(
      button: onTap != null,
      selected: current,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: flagged
                    ? AppColors.chipAmberFg
                    : current
                        ? AppColors.navy
                        : answered
                            ? AppColors.teal
                            : AppColors.border,
                width: flagged ? 2 : 1,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Text(
                  '$number',
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (flagged)
                  Positioned(
                    top: -9,
                    right: -9,
                    child: Icon(Icons.flag, size: 14, color: AppColors.chipAmberFg),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Check again" on a question: a flag the student sets to come back to it.
class CheckAgainButton extends StatelessWidget {
  const CheckAgainButton({super.key, required this.flagged, required this.onPressed});

  final bool flagged;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: flagged ? AppColors.chipAmberFg : AppColors.textSecondary,
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(flagged ? Icons.flag : Icons.outlined_flag, size: 18),
      label: Text(flagged ? l.playCheckAgainOn : l.playCheckAgain),
    );
  }
}

/// Owner 2026-12-04: on a computer, keys answer and move. 1–9 or A–I pick
/// the choice in that place on screen, Enter or → goes on, ← goes back.
/// Keys typed into a text field are left alone.
class PlayKeys extends StatelessWidget {
  const PlayKeys({
    super.key,
    required this.question,
    required this.onChoice,
    required this.onNext,
    required this.onBack,
    required this.child,
    this.enabled = true,
  });

  final PlayQuestion? question;
  final ValueChanged<int> onChoice;
  final VoidCallback? onNext;
  final VoidCallback? onBack;
  final Widget child;
  final bool enabled;

  static bool _typing() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!enabled || event is! KeyDownEvent || _typing()) {
      return KeyEventResult.ignored;
    }
    final q = question;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.arrowRight) {
      if (onNext == null) return KeyEventResult.ignored;
      onNext!();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (onBack == null) return KeyEventResult.ignored;
      onBack!();
      return KeyEventResult.handled;
    }
    if (q == null || HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final label = key.keyLabel.toUpperCase();
    int? position;
    if (label.length == 1) {
      final c = label.codeUnitAt(0);
      if (c >= 0x31 && c <= 0x39) position = c - 0x31; // 1–9
      if (c >= 0x41 && c <= 0x49) position = c - 0x41; // A–I
    }
    if (position == null) return KeyEventResult.ignored;
    final index = QuestionAnswerViewOrders.indexAt(q, position);
    if (index == null) return KeyEventResult.ignored;
    onChoice(index);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(autofocus: true, onKeyEvent: _onKey, child: child);
  }
}
