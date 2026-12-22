import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/l10n.dart';
import '../../../services/exercise_play_service.dart';
import 'play_layout.dart';
import 'question_answer_view.dart';
import 'story_pages.dart';

/// The story's text (owner 2026-12-21): beside the questions on a wide
/// screen, above them on a phone.
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.story, this.blanks = const {}});

  final String story;

  /// A cloze story's blanks: number -> the chosen word (see
  /// [StoryPages.blanks]); empty for an ordinary story.
  final Map<int, String?> blanks;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_stories_outlined, size: 18, color: AppColors.teal),
              const SizedBox(width: 6),
              Text(
                context.l10n.playStory,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.teal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StoryText(
            story: story,
            blanks: blanks,
            style: AppTextStyles.question.copyWith(fontSize: 19, height: 1.9),
          ),
        ],
      ),
    );
  }
}

/// A story's text; in a cloze story (owner 2026-12-22) each blank stands
/// out with its number, and shows the chosen word once there is one, so
/// the passage reads as the student filled it.
class StoryText extends StatelessWidget {
  const StoryText({super.key, required this.story, this.blanks = const {}, this.style});

  final String story;
  final Map<int, String?> blanks;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (blanks.isEmpty) return SelectableText(story, style: style);
    return SelectableText.rich(
      TextSpan(
        style: style,
        children: [
          for (final part in StoryPages.clozeParts(story, blanks.keys))
            if (part is int) _blank(part, blanks[part]) else TextSpan(text: part as String),
        ],
      ),
    );
  }

  TextSpan _blank(int number, String? word) {
    final filled = word != null && word.isNotEmpty;
    return TextSpan(
      // Thin spaces keep the mark off the characters beside it.
      text: '\u2009${filled ? word : ' $number '}\u2009',
      style: TextStyle(
        color: AppColors.teal,
        backgroundColor: AppColors.teal.withValues(alpha: filled ? 0.16 : 0.08),
        decoration: TextDecoration.underline,
        decorationColor: AppColors.teal,
        decorationThickness: 2,
        fontWeight: filled ? null : FontWeight.w700,
      ),
    );
  }
}

/// "Questions 83–86 of 100" and every question of the story under it, each
/// with its own number and Mark to review. When [current] is not the first
/// one (picked in the map), the page scrolls to it.
class StoryQuestions extends StatefulWidget {
  const StoryQuestions({
    super.key,
    required this.page,
    required this.questions,
    required this.answerOf,
    required this.onChanged,
    required this.isFlagged,
    required this.onFlag,
    required this.enabled,
    required this.current,
    this.jumps = 0,
    this.keyPrefix = '',
  });

  /// The question the student is at; a new one on this page is scrolled to.
  final int current;

  /// Goes up each time a question is picked by its number, so picking the
  /// same one again scrolls to it again.
  final int jumps;

  final StoryPage page;
  final List<PlayQuestion> questions;
  final PlayAnswer? Function(PlayQuestion question) answerOf;
  final void Function(PlayQuestion question, PlayAnswer? answer) onChanged;
  final bool Function(PlayQuestion question) isFlagged;
  final void Function(PlayQuestion question) onFlag;
  final bool enabled;
  final String keyPrefix;

  @override
  State<StoryQuestions> createState() => _StoryQuestionsState();
}

class _StoryQuestionsState extends State<StoryQuestions> {
  final _keys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    // The first question: the page opens at its top, with the story.
    if (widget.current != widget.page.start) _toCurrent();
  }

  @override
  void didUpdateWidget(StoryQuestions old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current || old.jumps != widget.jumps) _toCurrent();
  }

  void _toCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[widget.current]?.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.02,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final w = widget;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.playQuestionsOf(w.page.start + 1, w.page.end + 1, w.questions.length),
          style: TextStyle(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (var i = w.page.start; i <= w.page.end; i++) ...[
          const SizedBox(height: 14),
          if (i > w.page.start) Divider(color: AppColors.border, height: 1),
          if (i > w.page.start) const SizedBox(height: 14),
          Row(
            key: _keys.putIfAbsent(i, GlobalKey.new),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.teal.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.teal,
                  ),
                ),
              ),
              // A cloze blank: which blank of the story these choices fill.
              if (StoryPages.blankAt(w.page, w.questions, i) case final n?) ...[
                const SizedBox(width: 10),
                Text(
                  l.playBlank(n),
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                ),
              ],
              const Spacer(),
              CheckAgainButton(
                flagged: w.isFlagged(w.questions[i]),
                onPressed: () => w.onFlag(w.questions[i]),
              ),
            ],
          ),
          const SizedBox(height: 8),
          QuestionAnswerView(
            key: ValueKey('${w.keyPrefix}${w.questions[i].id}'),
            question: StoryPages.withoutStory(w.questions[i], w.page.story),
            answer: w.answerOf(w.questions[i]),
            onChanged: (a) => w.onChanged(w.questions[i], a),
            enabled: w.enabled,
            autofocus: false,
          ),
        ],
      ],
    );
  }
}
