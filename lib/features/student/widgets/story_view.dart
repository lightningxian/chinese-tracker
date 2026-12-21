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
  const StoryCard({super.key, required this.story});

  final String story;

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
          SelectableText(
            story,
            style: AppTextStyles.question.copyWith(fontSize: 19, height: 1.9),
          ),
        ],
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
