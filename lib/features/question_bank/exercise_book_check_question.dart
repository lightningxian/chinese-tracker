part of 'exercise_book_check_screen.dart';

/// One question of an opened worksheet: its text and its answer, which can
/// be changed here. A new part or a new story is shown above it once.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    super.key,
    required this.vm,
    required this.s,
    required this.q,
  });

  final ExerciseBookCheckViewModel vm;
  final int s;
  final int q;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final questions = vm.sheets[s].questions;
    final question = questions[q];
    final before = q == 0 ? null : questions[q - 1];
    final section = question.item.section?.trim() ?? '';
    final story = question.story.trim();
    final text = question.text.trim().isNotEmpty
        ? question.text.trim()
        : question.item.prompt.trim();
    final missing = question.needsAnswer;
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (section.isNotEmpty && section != before?.item.section?.trim())
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
              child: Text(
                section,
                style: AppTextStyles.question.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy),
              ),
            ),
          if (story.isNotEmpty && story != before?.story.trim())
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.chipBlueBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(story, style: AppTextStyles.question),
            ),
          Container(
            foregroundDecoration: missing
                ? BoxDecoration(
                    border:
                        Border.all(color: AppColors.chipAmberFg, width: 1.5),
                    borderRadius: BorderRadius.circular(16),
                  )
                : null,
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${q + 1}.',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: AppColors.navy),
                      ),
                      Text(
                        l.bookCheckPage(question.page),
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                      if (missing)
                        StatusPill(
                            label: l.bankTextNoAnswerYet,
                            color: AppColors.chipAmberFg),
                    ],
                  ),
                  if (text.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(text, style: AppTextStyles.question),
                  ],
                  ..._picture(l, question),
                  const SizedBox(height: 10),
                  _answer(l, question),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _picture(AppLocalizations l, BookQuestion question) {
    final picture = question.picture;
    if (picture == null &&
        question.pictureSpot == null &&
        question.type != ExerciseType.pictureSentence) {
      return const [];
    }
    final none =
        _NoteLine(Icons.image_not_supported_outlined, AppColors.chipAmberFg,
            l.bookCheckNoPicture);
    return [
      const SizedBox(height: 8),
      if (picture == null)
        none
      else
        Align(
          alignment: Alignment.centerLeft,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              picture,
              height: 140,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => none,
            ),
          ),
        ),
    ];
  }

  Widget _answer(AppLocalizations l, BookQuestion question) {
    final item = question.item;
    switch (question.type) {
      case ExerciseType.typeHanzi || ExerciseType.typePinyin:
        return _AnswerField(
          text: vm.textOf(s, q),
          label: l.bookCheckAnswerField,
          help: l.bookCheckAnswerFieldHelp,
          onChanged:
              vm.canEdit(s) ? (text) => vm.setAccepted(s, q, text) : null,
        );
      case ExerciseType.composeSentences:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l.bookCheckWords(vm.wordsOf(s, q).join(' / ')),
              style: AppTextStyles.questionDetail,
            ),
            const SizedBox(height: 10),
            _AnswerField(
              text: vm.textOf(s, q),
              label: l.bookCheckOrderField,
              help: l.bookCheckAnswerFieldHelp,
              error: vm.orderIsWrong(s, q) ? l.bookCheckOrderWrong : null,
              onChanged:
                  vm.canEdit(s) ? (text) => vm.setOrder(s, q, text) : null,
            ),
          ],
        );
      case ExerciseType.multipleChoice ||
            ExerciseType.listening ||
            ExerciseType.matching ||
            ExerciseType.readingCloze:
        return _choices(l, question);
      case ExerciseType.pictureSentence ||
            ExerciseType.essay ||
            ExerciseType.fillBlanks:
        return Text(QuestionBankText.answerLine(l, item),
            style: AppTextStyles.questionDetail);
    }
  }

  Widget _choices(AppLocalizations l, BookQuestion question) {
    final options = question.item.question.options;
    if (options.isEmpty) {
      return Text(l.bankTextNoOptionsYet, style: AppTextStyles.questionDetail);
    }
    final right =
        question.needsAnswer ? -1 : question.item.question.correctIndex;
    final tiles = [
      for (final (i, option) in options.indexed)
        _ChoiceTile(
          letter: String.fromCharCode(65 + i),
          text: option,
          right: i == right,
          onTap: vm.canEdit(s) ? () => vm.setChoice(s, q, i) : null,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (question.needsAnswer && vm.canEdit(s)) ...[
          Text(l.bookCheckTapToSet, style: AppTextStyles.questionDetail),
          const SizedBox(height: 6),
        ],
        // A word box is on every question of its worksheet: side by side
        // it takes a few lines instead of a whole screen.
        if (options.length > 4)
          Wrap(spacing: 8, runSpacing: 8, children: tiles)
        else
          for (final tile in tiles)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: tile),
      ],
    );
  }
}

/// A choice; a tap makes it the right answer.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.letter,
    required this.text,
    required this.right,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool right;

  /// Null = cannot be changed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: right,
        child: Material(
          color: right ? AppColors.chipGreenBg : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: right ? AppColors.success : AppColors.border,
              width: right ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: right ? AppColors.success : AppColors.navy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(text, style: AppTextStyles.question)),
                  if (right) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.check_circle,
                        size: 20, color: AppColors.success),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}

/// The answer of a typed question. The view model keeps the text, so it is
/// still there when the card is scrolled away and back.
class _AnswerField extends StatefulWidget {
  const _AnswerField({
    required this.text,
    required this.label,
    required this.help,
    required this.onChanged,
    this.error,
  });

  final String text;
  final String label;
  final String help;
  final String? error;

  /// Null = cannot be changed.
  final ValueChanged<String>? onChanged;

  @override
  State<_AnswerField> createState() => _AnswerFieldState();
}

class _AnswerFieldState extends State<_AnswerField> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _controller,
        enabled: widget.onChanged != null,
        onChanged: widget.onChanged,
        minLines: 1,
        maxLines: 4,
        style: AppTextStyles.question,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.help,
          helperMaxLines: 3,
          errorText: widget.error,
          errorMaxLines: 3,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      );
}
