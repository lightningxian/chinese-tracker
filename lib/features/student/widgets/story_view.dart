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
/// with its own number and Mark to review.
class StoryQuestions extends StatelessWidget {
  const StoryQuestions({
    super.key,
    required this.page,
    required this.questions,
    required this.answerOf,
    required this.onChanged,
    required this.isFlagged,
    required this.onFlag,
    required this.enabled,
    this.keyPrefix = '',
  });

  final StoryPage page;
  final List<PlayQuestion> questions;
  final PlayAnswer? Function(PlayQuestion question) answerOf;
  final void Function(PlayQuestion question, PlayAnswer? answer) onChanged;
  final bool Function(PlayQuestion question) isFlagged;
  final void Function(PlayQuestion question) onFlag;
  final bool enabled;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.playQuestionsOf(page.start + 1, page.end + 1, questions.length),
          style: TextStyle(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (var i = page.start; i <= page.end; i++) ...[
          const SizedBox(height: 14),
          if (i > page.start) Divider(color: AppColors.border, height: 1),
          if (i > page.start) const SizedBox(height: 14),
          Row(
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
              if (StoryPages.blankAt(page, questions, i) case final n?) ...[
                const SizedBox(width: 10),
                Text(
                  l.playBlank(n),
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                ),
              ],
              const Spacer(),
              CheckAgainButton(
                flagged: isFlagged(questions[i]),
                onPressed: () => onFlag(questions[i]),
              ),
            ],
          ),
          const SizedBox(height: 8),
          QuestionAnswerView(
            key: ValueKey('$keyPrefix${questions[i].id}'),
            question: StoryPages.withoutStory(questions[i], page.story),
            answer: answerOf(questions[i]),
            onChanged: (a) => onChanged(questions[i], a),
            enabled: enabled,
          ),
        ],
      ],
    );
  }
}
