import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/shell_tabs.dart' show CloseOnAddressChange;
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
    this.pageKey,
  });

  /// Which page is open (its first question). Another page opens at its top
  /// (owner 2026-12-22: it kept the scroll of the page before).
  final Object? pageKey;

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
      // One page that scrolls. All of it is built (no lazy list), so a
      // question further down can be scrolled to.
      Widget page(String part, EdgeInsets padding, List<Widget> children) =>
          SingleChildScrollView(
            key: ValueKey((part, pageKey)),
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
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
                  child: page('play-side',
                      const EdgeInsets.fromLTRB(20, 20, 12, 28), [...top, ...side]),
                ),
                VerticalDivider(width: 1, color: AppColors.border),
                Expanded(
                  child: page('play-main',
                      const EdgeInsets.fromLTRB(20, 20, 20, 28), main),
                ),
              ],
            ),
          ),
        );
      } else {
        content = Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: paperWidth),
            child: page('play-main', const EdgeInsets.fromLTRB(20, 20, 20, 28),
                [...top, ...side, ...main]),
          ),
        );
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
/// (teal), marked to review (orange flag). Tap one to go there.
///
/// Owner 2026-12-18 ("still hard to navigate"): on a phone the strip keeps
/// the current number in view, shows where each section starts, and the
/// count in front opens [QuestionOverviewSheet] (every question by section,
/// first unanswered, submit). In the rail ([rail]) the numbers are grouped
/// by section with a Submit button under them.
class QuestionMap extends StatefulWidget {
  const QuestionMap({
    super.key,
    required this.count,
    required this.current,
    required this.isAnswered,
    required this.isFlagged,
    required this.onTap,
    required this.rail,
    this.showKeys = true,
    this.sections = const [],
    this.onSubmit,
  });

  final int count;
  final int current;
  final bool Function(int index) isAnswered;
  final bool Function(int index) isFlagged;
  final ValueChanged<int> onTap;
  final bool rail;

  /// The keyboard hint under the legend (rail only).
  final bool showKeys;

  /// The section heading of each question (may be empty or shorter).
  final List<String> sections;

  /// Send the answers (shown in the overview sheet and the rail).
  final VoidCallback? onSubmit;

  @override
  State<QuestionMap> createState() => _QuestionMapState();
}

/// Runs of questions that share a section heading, in order.
@visibleForTesting
List<(String, List<int>)> questionGroups(int count, List<String> sections) {
  final groups = <(String, List<int>)>[];
  for (var i = 0; i < count; i++) {
    final name = i < sections.length ? sections[i].trim() : '';
    if (groups.isEmpty || groups.last.$1 != name) {
      groups.add((name, [i]));
    } else {
      groups.last.$2.add(i);
    }
  }
  return groups;
}

/// The short mark of a section for the phone strip: "一、选择" from
/// "一、选择正确的意思" (a lone 一 reads as a dash), else its first words.
String _partNumber(String n) {
  const digits = {'一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9, '十': 10};
  return '${digits[n] ?? n}';
}

@visibleForTesting
String sectionMark(String section) {
  final s = section.trim();
  if (s.isEmpty) return '';
  final comma = s.indexOf('、');
  if (comma > 0 && comma <= 3) {
    final rest = s.substring(comma + 1).split(RegExp(r'[\s·:：]'))[0];
    final short = rest.length <= 2 ? rest : rest.substring(0, 2);
    // An HSK paper's parts (owner 2026-12-21): "阅读 1", "阅读 3", not the
    // same "三、阅读" twice.
    final part = RegExp(r'第\s*([一二三四五六七八九十\d]+)\s*部分').firstMatch(s);
    if (part != null) return '$short ${_partNumber(part.group(1)!)}';
    return '${s.substring(0, comma + 1)}$short';
  }
  for (final sep in ['·', ':', '：', '.', ' ']) {
    final at = s.indexOf(sep);
    if (at > 0 && at <= 6) return s.substring(0, at).trim();
  }
  return s.length <= 10 ? s : '${s.substring(0, 9)}…';
}

class _QuestionMapState extends State<QuestionMap> {
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _followCurrent(animate: false);
  }

  @override
  void didUpdateWidget(QuestionMap old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _followCurrent();
  }

  /// Keeps the current number in the middle of the strip.
  void _followCurrent({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentKey.currentContext;
      if (ctx == null || !mounted || widget.rail) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  int get _answered => [for (var i = 0; i < widget.count; i++) if (widget.isAnswered(i)) i].length;

  Widget _tile(int i, {double size = 36}) => _MapTile(
        key: i == widget.current ? _currentKey : null,
        number: i + 1,
        current: i == widget.current,
        answered: widget.isAnswered(i),
        flagged: widget.isFlagged(i),
        size: size,
        onTap: () => widget.onTap(i),
      );

  void _openOverview() {
    QuestionOverviewSheet.show(
      context,
      count: widget.count,
      current: widget.current,
      isAnswered: widget.isAnswered,
      isFlagged: widget.isFlagged,
      sections: widget.sections,
      onTap: widget.onTap,
      onSubmit: widget.onSubmit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final w = widget;
    final answered = _answered;
    final groups = questionGroups(w.count, w.sections);
    final hasSections = groups.length > 1 || (groups.isNotEmpty && groups.first.$1.isNotEmpty);
    if (!w.rail) {
      final done = answered == w.count;
      return Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 10, right: 6),
            child: Tooltip(
              message: l.playAllQuestions,
              child: Material(
                color: AppColors.teal.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _openOverview,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.grid_view_rounded, size: 18, color: AppColors.teal),
                        const SizedBox(width: 6),
                        Text(
                          '$answered/${w.count}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: done ? AppColors.success : AppColors.navy,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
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
                  for (final (gi, (name, indices)) in groups.indexed) ...[
                    if (hasSections && name.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(left: gi == 0 ? 0 : 6, right: 6),
                        child: Text(
                          sectionMark(name),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppColors.teal,
                          ),
                        ),
                      ),
                    for (final i in indices)
                      Padding(padding: const EdgeInsets.only(right: 6), child: _tile(i)),
                    if (gi + 1 < groups.length)
                      Container(
                        width: 1,
                        height: 26,
                        margin: const EdgeInsets.only(right: 6),
                        color: AppColors.border,
                      ),
                  ],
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
          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 15),
        ),
        const SizedBox(height: 2),
        Text(l.exercisePlayAnsweredOf(answered, w.count), style: small),
        const SizedBox(height: 12),
        for (final (name, indices) in groups) ...[
          if (hasSections && name.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.teal),
              ),
            ),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final i in indices) _tile(i)]),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        _Legend(
          swatch: const _MapTile(number: 1, current: false, answered: true, flagged: false, onTap: null),
          text: l.playLegendAnswered,
        ),
        _Legend(
          swatch: const _MapTile(number: 1, current: false, answered: false, flagged: true, onTap: null),
          text: l.playCheckAgain,
        ),
        if (w.onSubmit != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: w.onSubmit,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: Text(l.exercisePlaySubmitAnswers),
            ),
          ),
        ],
        if (w.showKeys) ...[
          const SizedBox(height: 12),
          Text(l.playKeysHint, style: small),
        ],
      ],
    );
  }
}

/// Every question at once, by section (owner 2026-12-18): tap a number to
/// go there, jump to the first one without an answer, or send.
class QuestionOverviewSheet extends StatelessWidget {
  const QuestionOverviewSheet({
    super.key,
    required this.count,
    required this.current,
    required this.isAnswered,
    required this.isFlagged,
    required this.onTap,
    this.sections = const [],
    this.onSubmit,
  });

  final int count;
  final int current;
  final bool Function(int index) isAnswered;
  final bool Function(int index) isFlagged;
  final ValueChanged<int> onTap;
  final List<String> sections;
  final VoidCallback? onSubmit;

  static Future<void> show(
    BuildContext context, {
    required int count,
    required int current,
    required bool Function(int index) isAnswered,
    required bool Function(int index) isFlagged,
    required ValueChanged<int> onTap,
    List<String> sections = const [],
    VoidCallback? onSubmit,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => CloseOnAddressChange(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          minChildSize: 0.35,
          maxChildSize: 0.95,
          builder: (ctx, controller) => QuestionOverviewSheet(
            count: count,
            current: current,
            isAnswered: isAnswered,
            isFlagged: isFlagged,
            sections: sections,
            onTap: (i) {
              Navigator.of(ctx).pop();
              onTap(i);
            },
            onSubmit: onSubmit == null
                ? null
                : () {
                    Navigator.of(ctx).pop();
                    onSubmit();
                  },
          )._list(ctx, controller),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, ScrollController? controller) {
    final l = context.l10n;
    final groups = questionGroups(count, sections);
    final answered = [for (var i = 0; i < count; i++) if (isAnswered(i)) i];
    final firstOpen = [for (var i = 0; i < count; i++) if (!isAnswered(i)) i].firstOrNull;
    final small = TextStyle(color: AppColors.textSecondary, fontSize: 13);
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          l.playAllQuestions,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.navy),
        ),
        const SizedBox(height: 2),
        Text(l.exercisePlayAnsweredOf(answered.length, count), style: small),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          children: [
            _Legend(
              swatch: const _MapTile(number: 1, current: false, answered: true, flagged: false, onTap: null),
              text: l.playLegendAnswered,
              inline: true,
            ),
            _Legend(
              swatch: const _MapTile(number: 1, current: false, answered: false, flagged: false, onTap: null),
              text: l.playLegendOpen,
              inline: true,
            ),
            _Legend(
              swatch: const _MapTile(number: 1, current: false, answered: false, flagged: true, onTap: null),
              text: l.playCheckAgain,
              inline: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (name, indices) in groups) ...[
          if (name.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                name,
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.teal),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in indices)
                _MapTile(
                  number: i + 1,
                  current: i == current,
                  answered: isAnswered(i),
                  flagged: isFlagged(i),
                  size: 44,
                  onTap: () => onTap(i),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (firstOpen != null)
          OutlinedButton.icon(
            onPressed: () => onTap(firstOpen),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.skip_next_outlined),
            label: Text(l.playFirstUnanswered(firstOpen + 1)),
          ),
        if (onSubmit != null) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.success,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.check),
            label: Text(l.exercisePlaySubmitAnswers),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _list(context, null);
}

class _Legend extends StatelessWidget {
  const _Legend({required this.swatch, required this.text, this.inline = false});

  final Widget swatch;
  final String text;

  /// In a Wrap (the overview sheet): only as wide as it needs.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: TextStyle(color: AppColors.textSecondary, fontSize: 12));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisSize: inline ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Transform.scale(scale: 0.7, child: swatch),
          const SizedBox(width: 6),
          if (inline) label else Expanded(child: label),
        ],
      ),
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({
    super.key,
    this.size = 36,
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
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = current
        ? AppColors.navy
        : answered
            ? AppColors.teal.withValues(alpha: 0.34)
            : AppColors.card;
    // Owner 2026-12-18: answered must read as filled at a glance.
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
            width: size,
            height: size,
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
