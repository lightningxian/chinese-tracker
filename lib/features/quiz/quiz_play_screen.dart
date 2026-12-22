import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/session/active_firebase.dart';
import '../../core/session/preview_session.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/screen_guard.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confetti_burst.dart';
import '../../l10n/l10n.dart';
import '../../services/quiz_service.dart';
import 'quiz_play_view_model.dart';
import 'quiz_voice.dart';

/// `/student/quiz/:hsk/:level`: one level, its new words first, a question at a time; a tap on
/// a choice moves on; the result shows the stars, what was right, and
/// opens the next level after a pass (owner 2026-12-16).
class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({super.key, required this.hsk, required this.levelNo, this.source, this.voice});

  final int hsk;

  /// 0 = practise the missed words ([quizMistakesLevel]).
  final int levelNo;
  final QuizSource? source;
  final QuizVoice? voice;

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  late final QuizPlayViewModel _vm;

  @override
  void initState() {
    super.initState();
    ScreenGuard.hold(this);
    _vm = QuizPlayViewModel(
      hsk: widget.hsk,
      levelNo: widget.levelNo,
      source: widget.source ?? QuizService(),
      voice: widget.voice ?? DeviceQuizVoice.instance,
    )..addListener(_changed);
    _vm.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ScreenGuard.release(this);
    _vm
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final level = _vm.level;
    final title = _vm.mistakes
        ? l.quizMistakesTitle
        : (level?.exam == true ? l.quizExamLevel(_vm.levelNo) : l.quizLevel(_vm.levelNo));
    return Scaffold(
      appBar: AppBar(
        title: Text('HSK ${widget.hsk} · $title'),
        bottom: _vm.phase == QuizPhase.playing && _vm.count > 0
            ? PreferredSize(
                preferredSize: const Size.fromHeight(6),
                child: LinearProgressIndicator(
                  value: (_vm.index + (_vm.picked == null ? 0 : 1)) / _vm.count,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  color: level?.exam == true ? AppColors.chipAmberFg : AppColors.teal,
                ),
              )
            : null,
      ),
      body: switch (_vm.phase) {
        QuizPhase.loading => const Center(child: CircularProgressIndicator()),
        QuizPhase.checking => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l.quizChecking, style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        QuizPhase.failed when _vm.noMistakes => EmptyState(
            icon: Icons.task_alt,
            title: l.quizMistakesCleared,
            subtitle: l.quizNoMistakes,
            action: OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.quizBackToMap)),
          ),
        QuizPhase.failed => EmptyState(
            icon: _vm.notOpen ? Icons.lock_outline : Icons.cloud_off_outlined,
            title: _vm.notOpen ? l.quizNotOpen : l.quizStartFailed,
            subtitle: _vm.notOpen ? l.quizLevelLocked : (_vm.error ?? ''),
            action: _vm.notOpen
                ? null
                : FilledButton.icon(
                    onPressed: _vm.canResend ? _vm.send : _vm.retry,
                    icon: const Icon(Icons.refresh),
                    label: Text(_vm.canResend ? l.testsSendAgain : l.quizTryAgain),
                  ),
          ),
        QuizPhase.words => _WordsView(vm: _vm),
        QuizPhase.playing => _QuestionView(vm: _vm),
        QuizPhase.result => _ResultView(vm: _vm, onBack: () => Navigator.of(context).maybePop()),
      },
    );
  }
}

/// The words a level brings, one card each, before its questions
/// (owner 2026-12-22). The buttons stay in one place from card to card.
class _WordsView extends StatelessWidget {
  const _WordsView({required this.vm});

  final QuizPlayViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final word = vm.newWords[vm.wordIndex];
    final secondary = TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.quizNewWords, textAlign: TextAlign.center, style: secondary),
                const SizedBox(height: 4),
                Text(
                  l.quizWordOf(vm.wordIndex + 1, vm.newWords.length),
                  textAlign: TextAlign.center,
                  style: secondary,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                            children: [
                              Text(
                                word.hanzi,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.question
                                    .copyWith(fontSize: 64, height: 1.3, color: AppColors.navy),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                word.pinyin,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 24, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                word.meaning,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 20,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navy,
                                ),
                              ),
                              if (vm.canSpeak) ...[
                                const SizedBox(height: 12),
                                IconButton(
                                  tooltip: l.quizHearWord,
                                  iconSize: 32,
                                  onPressed: () => vm.speak(word.hanzi),
                                  icon: Icon(Icons.volume_up_outlined, color: AppColors.teal),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (vm.canSkipWords)
                  Align(child: TextButton(onPressed: vm.startQuestions, child: Text(l.quizSkipWords))),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: vm.wordIndex == 0 ? null : vm.previousWord,
                        child: Text(l.quizWordBack, textAlign: TextAlign.center),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: vm.onLastWord ? vm.startQuestions : vm.nextWord,
                        child: Text(
                          vm.onLastWord ? l.quizStartQuestions : l.quizWordNext,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionView extends StatelessWidget {
  const _QuestionView({required this.vm});

  final QuizPlayViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final q = vm.question!;
    final ask = switch (q.type) {
      'hanzi' => l.quizAskHanzi,
      'pinyin' => l.quizAskPinyin,
      'reading' => l.quizAskReading,
      'listen' => l.quizAskListen,
      _ => l.quizAskMeaning,
    };
    final sayNow = vm.canSpeak ? q.sayBeforeAnswer : '';
    final promptStyle = q.promptIsHanzi
        ? AppTextStyles.question.copyWith(fontSize: 48, height: 1.3, color: AppColors.navy)
        : TextStyle(fontSize: q.type == 'reading' ? 32 : 20, fontWeight: FontWeight.w700, color: AppColors.navy, height: 1.4);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            Text(
              l.quizQuestionOf(vm.index + 1, vm.count),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Text(ask, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
            const SizedBox(height: 12),
            if (q.isListen)
              Center(
                child: Tooltip(
                  message: l.quizPlaySound,
                  child: Material(
                    color: AppColors.teal,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => vm.speak(q.say),
                      child: const Padding(
                        padding: EdgeInsets.all(26),
                        child: Icon(Icons.volume_up_rounded, size: 48, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              )
            else
              Text(q.prompt, textAlign: TextAlign.center, style: promptStyle),
            if (sayNow.isNotEmpty && !q.isListen)
              Center(
                child: IconButton(
                  tooltip: l.quizHearWord,
                  onPressed: () => vm.speak(sayNow),
                  icon: Icon(Icons.volume_up_outlined, color: AppColors.teal),
                ),
              ),
            const SizedBox(height: 28),
            for (final (i, option) in q.options.indexed) ...[
              _OptionButton(
                letter: String.fromCharCode(65 + i),
                text: option,
                hanzi: q.optionsAreHanzi,
                picked: vm.picked == i,
                onTap: vm.picked == null ? () => vm.choose(i) : null,
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.letter,
    required this.text,
    required this.hanzi,
    required this.picked,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool hanzi;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: picked ? AppColors.teal : AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: picked ? AppColors.teal : AppColors.border),
          ),
          child: Row(
            children: [
              Text(
                letter,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: picked ? Colors.white : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: hanzi
                      ? AppTextStyles.question.copyWith(
                          fontSize: 24,
                          color: picked ? Colors.white : AppColors.navy,
                        )
                      : TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: picked ? Colors.white : AppColors.navy,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.vm, required this.onBack});

  final QuizPlayViewModel vm;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = vm.result!;
    final level = vm.level!;
    // Owner 2026-12-22: looked at as a real student, a pass opens nothing.
    final notSaved = ActiveFirebase.isPreview &&
        context.read<PreviewSession?>()?.current?.isSample != true;
    final showNext = vm.hasNext && !notSaved;
    final stars = r.passed ? quizStars(r.score, pass: 0) : 0;
    final lastDone = r.passed && !vm.hasNext && !vm.mistakes;
    final next = r.missedNext;
    final message = vm.mistakes
        ? (r.missed == 0
            ? l.quizMistakesCleared
            : r.missedDue == 0 && next != null
                ? l.quizMistakesRest(AppDates.dayWithWeekday(next))
                : l.quizMistakesDueLeft(r.missedDue))
        : level.exam
            ? (r.passed
                ? (notSaved ? l.quizPassed : l.quizExamPassed)
                : l.quizExamNotPassed(r.pass, r.total))
            : (r.passed ? l.quizPassed : l.quizNotPassed(r.pass, r.total));
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (notSaved)
              Text(
                l.previewNotSaved,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var s = 0; s < 3; s++)
                  Icon(
                    s < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 52,
                    color: s < stars ? AppColors.chipAmberFg : AppColors.border,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l.quizScore(r.correct, r.total),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.navy),
            ),
            const SizedBox(height: 6),
            Text(
              lastDone ? l.quizPathDone : message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: r.passed ? AppColors.success : AppColors.error,
              ),
            ),
            const SizedBox(height: 20),
            if (showNext)
              FilledButton.icon(
                onPressed: vm.nextLevel,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                icon: const Icon(Icons.arrow_forward),
                label: Text(l.quizNextLevel),
              ),
            if (showNext) const SizedBox(height: 10),
            if (!vm.mistakes || r.missed > 0)
              OutlinedButton.icon(
                onPressed: vm.retry,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.replay),
                label: Text(vm.mistakes ? l.quizPractiseAgain : l.quizTryAgain),
              ),
            const SizedBox(height: 10),
            TextButton(onPressed: onBack, child: Text(l.quizBackToMap)),
            const SizedBox(height: 20),
            Text(
              l.quizReview,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.navy),
            ),
            const SizedBox(height: 8),
            for (final (i, q) in level.questions.indexed)
              _ReviewRow(
                number: i + 1,
                question: q,
                line: i < r.review.length ? r.review[i] : null,
                onSay: vm.canSpeak ? vm.speak : null,
              ),
          ],
        ),
      ),
    );
    if (!r.passed) return body;
    return Stack(children: [body, const Positioned.fill(child: ConfettiBurst())]);
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.number, required this.question, required this.line, this.onSay});

  final int number;
  final QuizQuestion question;
  final QuizReviewLine? line;
  final void Function(String word)? onSay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = line;
    final right = r == null || r.answer >= question.options.length ? '' : question.options[r.answer];
    final given = r?.given;
    final givenText = given == null || given >= question.options.length ? null : question.options[given];
    final ok = r?.correct == true;
    final hanziPrompt = question.promptIsHanzi;
    final word = r == null ? '' : question.wordAfterAnswer(r.answer);
    // A listening question has no prompt text: say what it asked.
    final promptText = question.isListen ? l.quizAskListen : question.prompt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ok ? Icons.check_circle : Icons.cancel, color: ok ? AppColors.success : AppColors.error, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number. $promptText',
                    style: hanziPrompt
                        ? AppTextStyles.question.copyWith(fontSize: 18, color: AppColors.navy)
                        : TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    right,
                    style: question.optionsAreHanzi
                        ? AppTextStyles.question.copyWith(fontSize: 18, color: AppColors.success)
                        : TextStyle(color: AppColors.success, fontWeight: FontWeight.w600),
                  ),
                  if (!ok)
                    Text(
                      givenText == null ? l.quizNoAnswer : l.quizYourAnswer(givenText),
                      style: TextStyle(color: AppColors.error, fontSize: 13),
                    ),
                ],
              ),
            ),
            if (onSay != null && word.isNotEmpty)
              IconButton(
                tooltip: context.l10n.quizHearWord,
                visualDensity: VisualDensity.compact,
                onPressed: () => onSay!(word),
                icon: Icon(Icons.volume_up_outlined, color: AppColors.teal),
              ),
          ],
        ),
      ),
    );
  }
}
