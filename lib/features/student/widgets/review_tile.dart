import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/l10n.dart';
import '../../../models/exercise_review.dart';
import '../../../models/exercise_type.dart';
import '../../../services/exercise_play_service.dart';
import '../../quiz/quiz_voice.dart';
import 'question_answer_view.dart';
import 'review_audio.dart';

/// One question of the review: the whole question with its picture, what was
/// answered, the right answer, why, the teacher's marks and the words worth
/// learning.
class ReviewTile extends StatelessWidget {
  const ReviewTile({
    super.key,
    required this.number,
    required this.question,
    required this.check,
    required this.given,
    required this.audio,
    this.answersSaved = true,
    this.others = false,
    this.words = const [],
    this.voice,
    this.onWordsOpened,
  });

  final int number;
  final PlayQuestion question;
  final AnswerCheck? check;
  final PlayAnswer? given;
  final ReviewAudio audio;

  /// False when the attempt is from before answers were kept: the tile then
  /// says nothing about what was answered.
  final bool answersSaved;

  /// Read by someone else than the student who answered.
  final bool others;
  final List<ReviewWord> words;

  /// The device's Mandarin voice; null = no speaker buttons.
  final QuizVoice? voice;
  final VoidCallback? onWordsOpened;

  String _prompt(AppLocalizations l) {
    if (question.type == ExerciseType.pictureSentence) {
      return l.exercisePlayReviewPictureSentence(question.keyword);
    }
    if (question.prompt.isNotEmpty) return question.prompt;
    if (question.isCompose) return l.exercisePlayReviewCompose;
    return l.exercisePlayReviewQuestionNumber(number);
  }

  String? get _yourAnswer {
    final a = given;
    if (a == null) return null;
    final index = a.index;
    if (index != null) return _option(index);
    final order = a.order;
    if (order != null) return order.join(' ');
    // Fill in the blanks: one line per blank.
    if (question.type == ExerciseType.fillBlanks) {
      return a.text?.split('\n').join(' / ');
    }
    return a.text;
  }

  String? _correctAnswer(AppLocalizations l) {
    final c = check;
    if (c == null) return null;
    final index = c.correctIndex;
    if (index != null && !question.isCompose && !question.isTyped) {
      return _option(index);
    }
    if (c.correctOrder.isNotEmpty) return c.correctOrder.join(' ');
    if (c.accepted.isNotEmpty) return c.accepted.join(' / ');
    if (c.keyword.isNotEmpty) return l.exercisePlayReviewKeywordKey(c.keyword);
    return null;
  }

  /// A choice as the review shows it. Text choices are shuffled on screen,
  /// so their letter would not match what the student saw (owner 2026-12-18:
  /// "B hello" came back as "A. hello"): the text alone. Pictures and the
  /// word bank keep their letters, which are shown in their own order.
  String _option(int index) {
    final options = question.options;
    final letter = String.fromCharCode(65 + index);
    if (question.hasPictureOptions) return letter;
    if (index < 0 || index >= options.length) return letter;
    return question.usesWordBank || QuestionAnswerViewOrders.keeps(options)
        ? '$letter. ${options[index]}'
        : options[index];
  }

  /// The picture of a choice, or null when the choices are text.
  String? _picture(int? index) {
    final urls = question.optionImageUrls;
    if (index == null || index < 0 || index >= urls.length) return null;
    return urls[index].isEmpty ? null : urls[index];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = check;
    final correct = c?.correct == true;
    final noKey = c?.noKey == true;
    final skipped = given == null && answersSaved;
    // Build 2A: half credit, or waiting for the teacher (free writing).
    final waiting = c?.needsMarking == true;
    final half = c?.isHalf == true;
    final marking = c?.marking;
    final marked = marking?.marked == true;
    final color = correct
        ? AppColors.success
        : skipped || noKey
            ? AppColors.textSecondary
            : (waiting || half)
                ? AppColors.chipAmberFg
                : AppColors.error;
    final yours = _yourAnswer;
    // Without the student's answer the key is what is left to learn from.
    final showKey = !noKey && (!correct || !answersSaved);
    final key = showKey ? _correctAnswer(l) : null;
    final yourPicture = _picture(given?.index);
    final keyPicture = showKey ? _picture(c?.correctIndex) : null;
    final explanation = c?.explanation.trim() ?? '';
    final amber = TextStyle(color: AppColors.chipAmberFg, fontSize: 13);

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              correct
                  ? Icons.check
                  : noKey
                      ? Icons.help_outline
                      : skipped
                          ? Icons.remove
                          : waiting
                              ? Icons.hourglass_top
                              : half
                                  ? Icons.star_half
                                  : Icons.close,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. ${_prompt(l)}',
                  style: AppTextStyles.question.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (question.audioUrl.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: ReviewAudioBar(
                      audio: audio,
                      url: question.audioUrl,
                      label: l.exercisePlayQuestionAudio,
                    ),
                  ),
                if (question.imageUrl.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        question.imageUrl,
                        height: 160,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const ImageFailedNote(),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                if (yourPicture != null || keyPicture != null) ...[
                  if (skipped)
                    Text(
                      l.exercisePlayNotAnswered,
                      style: TextStyle(color: color, fontSize: 14),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (yourPicture != null)
                          _ChoicePicture(
                            url: yourPicture,
                            letter: _option(given!.index!),
                            label: others ? l.reviewAnswerPicture : l.reviewYourAnswerPicture,
                            color: color,
                          ),
                        if (keyPicture != null)
                          _ChoicePicture(
                            url: keyPicture,
                            letter: _option(c!.correctIndex!),
                            label: l.reviewRightAnswerPicture,
                            color: AppColors.success,
                          ),
                      ],
                    ),
                  ),
                ] else if (answersSaved)
                  Text(
                    yours == null
                        ? l.exercisePlayNotAnswered
                        : others
                            ? l.reviewAnswerOf(yours)
                            : l.exercisePlayYourAnswer(yours),
                    style: TextStyle(color: color, fontSize: 14),
                  ),
                if (noKey)
                  Text(
                    l.reviewNoKey,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  )
                else if (waiting)
                  Text(
                    others
                        ? l.reviewWaitingMark
                        : half
                            ? l.playHalfWaiting
                            : l.playWaitingForTeacher,
                    style: amber,
                  )
                else if (half && !marked)
                  Text(
                    question.type == ExerciseType.fillBlanks
                        // The share of blanks right, final.
                        ? l.playPartRight(((c!.credit ?? 0) * 100).round())
                        : l.reviewHalfRight,
                    style: amber,
                  ),
                if ((c?.keywords ?? const []).isNotEmpty)
                  Text(
                    l.bankTextKeywords(c!.keywords.join(', ')),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                if (key != null && keyPicture == null)
                  Text(
                    l.exercisePlayCorrectAnswer(key),
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (showKey && (c?.alsoOrders ?? const []).isNotEmpty)
                  Text(
                    l.reviewAlsoRight(c!.alsoOrders.join(' / ')),
                    style: TextStyle(color: AppColors.success, fontSize: 14),
                  ),
                if (marked)
                  TeacherMarks(marking: marking!, maxPoints: c?.maxPoints ?? 1, others: others),
                if (explanation.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lightbulb_outline, size: 16, color: AppColors.teal),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            explanation,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (words.isNotEmpty) 
                  _WordsFold(words: words, voice: voice, onOpened: onWordsOpened),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A small picture of a choice with its letter, under "Your answer" or
/// "Correct answer".
class _ChoicePicture extends StatelessWidget {
  const _ChoicePicture({
    required this.url,
    required this.letter,
    required this.label,
    required this.color,
  });

  final String url;
  final String letter;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 124,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$label: $letter',
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Container(
              height: 92,
              width: 124,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color, width: 2),
              ),
              child: Image.network(
                url,
                fit: BoxFit.contain,
                semanticLabel: context.l10n.reviewPicture(letter),
                errorBuilder: (_, __, ___) => Center(
                  child: Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
                ),
              ),
            ),
          ],
        ),
      );
}

/// What the teacher gave and wrote for one answer.
class TeacherMarks extends StatelessWidget {
  const TeacherMarks({
    super.key,
    required this.marking,
    required this.maxPoints,
    this.others = false,
  });

  final ReviewMarking marking;
  final double maxPoints;
  final bool others;

  /// Same as `RUBRIC` in functions/marking.js.
  static const _rubricMax = {'grammar': 40, 'vocabulary': 30, 'content': 30};

  static String _points(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final rubric = marking.rubric;
    final small = TextStyle(color: AppColors.textSecondary, fontSize: 13);
    Widget words(String label, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: small),
              SelectableText(
                text,
                style: AppTextStyles.question.copyWith(fontSize: 15),
              ),
            ],
          ),
        );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.teal.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            others
                ? l.reviewMarks(_points(marking.points), _points(maxPoints))
                : l.testsMarkedPoints(_points(marking.points), _points(maxPoints)),
            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 14),
          ),
          if (rubric != null)
            Text(
              [
                for (final (part, label) in [
                  ('grammar', l.markingGrammar),
                  ('vocabulary', l.markingVocabulary),
                  ('content', l.markingContent),
                ])
                  if (rubric[part] != null) '$label ${rubric[part]}/${_rubricMax[part]}',
              ].join(' · '),
              style: small,
            ),
          if (marking.comment.isNotEmpty) words(l.reviewComment, marking.comment),
          if (marking.correction.isNotEmpty) words(l.reviewCorrection, marking.correction),
          if (marking.markedByName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l.reviewMarkedBy(marking.markedByName), style: small),
            ),
        ],
      ),
    );
  }
}

/// "Words (3)": the question's words from the Quiz lists, folded.
class _WordsFold extends StatelessWidget {
  const _WordsFold({required this.words, required this.voice, this.onOpened});

  final List<ReviewWord> words;
  final QuizVoice? voice;
  final VoidCallback? onOpened;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final indonesian = Localizations.localeOf(context).languageCode == 'id';
    String meaning(ReviewWord w) => [
          if (indonesian) ...[w.indonesian, w.english] else ...[w.english, w.indonesian],
        ].where((m) => m.isNotEmpty).join(' / ');
    return ExpansionTile(
      onExpansionChanged: (open) {
        if (open) onOpened?.call();
      },
      tilePadding: EdgeInsets.zero,
      dense: true,
      shape: const Border(),
      collapsedShape: const Border(),
      leading: Icon(Icons.translate, size: 18, color: AppColors.teal),
      title: Text(
        l.reviewWords(words.length),
        style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.w600),
      ),
      children: [
        for (final w in words)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: w.hanzi, style: AppTextStyles.question),
                        if (w.pinyin.isNotEmpty)
                          TextSpan(text: '  ${w.pinyin}', style: AppTextStyles.questionDetail),
                      ])),
                      if (meaning(w).isNotEmpty)
                        Text(meaning(w), style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                if (voice != null)
                  IconButton(
                    tooltip: l.quizHearWord,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => voice!.say(w.hanzi),
                    icon: Icon(Icons.volume_up_outlined, color: AppColors.teal),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
