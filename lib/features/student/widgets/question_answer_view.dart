import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/l10n.dart';
import '../../../models/exercise_type.dart';
import '../../../services/exercise_play_service.dart';

/// The answer area of one question, shared by the package player
/// (`ExerciseScreen`) and the supervised test player (`TestPlayerScreen`):
/// choices, picture choices, the word bank (matching / fill in the blank),
/// compose sentences and typed answers.
///
/// The view holds no answer of its own: it shows [answer] and reports every
/// change through [onChanged] (`null` = no answer). Give it a key per
/// question (`ValueKey(question.id)`) so a typed answer starts fresh on the
/// next question.
class QuestionAnswerView extends StatefulWidget {
  const QuestionAnswerView({
    super.key,
    required this.question,
    required this.answer,
    required this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = true,
  });

  /// A typed answer takes the keyboard at once on a wide screen; not on a
  /// story page, where it would scroll away from the story.
  final bool autofocus;

  final PlayQuestion question;
  final PlayAnswer? answer;
  final ValueChanged<PlayAnswer?> onChanged;

  /// Enter or Done in a typed answer (the player moves on); null = it only
  /// closes the keyboard.
  final VoidCallback? onSubmitted;
  final bool enabled;

  @override
  State<QuestionAnswerView> createState() => _QuestionAnswerViewState();
}

class _QuestionAnswerViewState extends State<QuestionAnswerView> {
  late final TextEditingController _typedController =
      TextEditingController(text: widget.answer?.text ?? '');

  PlayQuestion get _question => widget.question;
  int? get _selectedIndex => widget.answer?.index;

  /// Owner 2026-11-24: text choices come in a shuffled order, the same for
  /// a question every time it is shown in this app session (by question id).
  /// The answer sent is still the original index.
  static final Map<String, List<int>> _orders = {};

  static List<int> choiceOrder(String questionId, List<String> options,
      {int? seed}) {
    final count = options.length;
    if (namesLetters(options)) return List<int>.generate(count, (i) => i);
    final cached = _orders[questionId];
    if (cached != null && cached.length == count) return cached;
    final order = List<int>.generate(count, (i) => i)
      ..shuffle(Random(seed ?? questionId.hashCode ^ DateTime.now().millisecondsSinceEpoch));
    return _orders[questionId] = order;
  }

  static final _letters = RegExp(
      r'(?<![A-Za-z])[A-Da-d]\s*(&|和|、|,|，|/|dan|and|atau|or)\s*[A-Da-d](?![A-Za-z])'
      r'|(以上|上面)(都|皆|全|的?答案)|(all|none|both|semua) .*(above|di atas)|di atas (benar|salah)',
      caseSensitive: false);

  /// A choice that speaks about the others by letter or place ("A & B 都对",
  /// "以上都是") is only right in the printed order (owner 2026-12-24).
  static bool namesLetters(List<String> options) =>
      options.any(_letters.hasMatch);

  List<String> get _composeOrder => widget.answer?.order ?? const [];

  /// The segments not used yet, in their shuffled order.
  List<String> get _composeBank {
    final bank = List<String>.from(_question.segments);
    for (final segment in _composeOrder) {
      bank.remove(segment);
    }
    return bank;
  }

  @override
  void dispose() {
    _sourceTimer?.cancel();
    _typedController.dispose();
    for (final c in _blankControllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// Fill in the blanks (owner 2026-11-25): one field per blank; the answer
  /// sent is the blanks' text, one line each.
  late final List<TextEditingController> _blankControllers = () {
    final count = ExerciseType.blankMark
        .allMatches(widget.question.prompt)
        .length
        .clamp(1, 20);
    final given = (widget.answer?.text ?? '').split('\n');
    return [
      for (var i = 0; i < count; i++)
        TextEditingController(text: i < given.length ? given[i] : ''),
    ];
  }();

  /// A phone keyboard that opens by itself hides the question.
  bool get _keyboardFits =>
      widget.autofocus && MediaQuery.sizeOf(context).width >= 700;

  void _blankTyped() {
    final parts = [for (final c in _blankControllers) c.text.trim()];
    widget.onChanged(parts.every((p) => p.isEmpty)
        ? null
        : PlayAnswer.text(parts.join('\n')));
  }

  static const _circled = '①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯⑰⑱⑲⑳';

  Widget _buildFillBlanksQuestion(PlayQuestion question) {
    final l = context.l10n;
    var n = 0;
    // Each blank numbered in the sentence: `____` → `__①__`.
    final shown = question.prompt.replaceAllMapped(
      ExerciseType.blankMark,
      (_) => '__${_circled[(n++).clamp(0, 19)]}__',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          shown,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                height: 1.7,
              ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, c) in _blankControllers.indexed)
              SizedBox(
                width: 180,
                child: TextField(
                  controller: c,
                  enabled: widget.enabled,
                  autofocus: i == 0 && _keyboardFits,
                  style: AppTextStyles.question.copyWith(fontSize: 20),
                  textInputAction: i + 1 < _blankControllers.length
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onChanged: (_) => _blankTyped(),
                  onSubmitted: (_) {
                    if (i + 1 == _blankControllers.length) {
                      widget.onSubmitted?.call();
                    }
                  },
                  decoration: InputDecoration(
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      child: Text(
                        _circled[i.clamp(0, 19)],
                        style: TextStyle(
                          fontSize: 18,
                          color: AppColors.teal,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 0, minHeight: 0),
                    hintText: l.playBlankHint(i + 1),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  void _selectAnswer(int index) {
    if (!widget.enabled) return;
    widget.onChanged(PlayAnswer.index(index));
  }

  void _addComposeSegment(String segment) {
    if (!widget.enabled) return;
    widget.onChanged(PlayAnswer.order([..._composeOrder, segment]));
  }

  void _removeComposeSegment(int index) {
    if (!widget.enabled) return;
    final order = List<String>.from(_composeOrder)..removeAt(index);
    widget.onChanged(order.isEmpty ? null : PlayAnswer.order(order));
  }

  void _typed(String value) {
    final typed = value.trim();
    widget.onChanged(typed.isEmpty ? null : PlayAnswer.text(typed));
  }

  /// The question's picture above its answer area, for every type (owner
  /// 2026-12-22: word order, matching and typed questions left it out).
  @override
  Widget build(BuildContext context) {
    final url = _question.imageUrl;
    final body = _buildBody(context);
    if (url.isEmpty) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            url,
            height: 220,
            // Contain, not cover: an HSK picture must not lose its edges.
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const ImageFailedNote(),
          ),
        ),
        const SizedBox(height: 16),
        body,
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    final l = context.l10n;
    final question = _question;
    if (question.usesWordBank) {
      // Fill in the blank plays like matching: one shared bank, pick a letter.
      return _buildMatchingQuestion(question, question.options);
    }
    if (question.isCompose) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            question.prompt.isNotEmpty
                ? question.prompt
                : l.exercisePlayComposePrompt,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            l.exercisePlayComposeHint,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          _buildComposeList(),
        ],
      );
    }
    if (question.isTyped) return _buildTypedQuestion(question);
    final options = question.options;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Owner 2026-12-04: the question in the reading face, larger.
        // A cloze blank has no text of its own (its story shows the blank).
        if (question.prompt.isNotEmpty) ...[
          Text(
            question.prompt,
            style: AppTextStyles.question.copyWith(
              fontSize: 24,
              height: 1.6,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 20),
        ] else
          const SizedBox(height: 4),
        if (question.hasPictureOptions)
          _buildPictureOptions(question)
        else
          ...List.generate(options.length, (k) {
            // k = the place on screen, i = the original choice.
            final i = choiceOrder(question.id, options)[k];
            final selected = _selectedIndex == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              // The whole card lights up when chosen (no box inside a box).
              child: AppCard(
                onTap: () => _selectAnswer(i),
                padding: EdgeInsets.zero,
                child: Container(
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.teal.withValues(alpha: 0.08)
                        : null,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? AppColors.teal : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                  child: Row(
                    children: [
                      OptionLetter(index: k, selected: selected, size: 32),
                      const SizedBox(width: 12),
                      // Owner 2026-12-18: no tick on a chosen answer; a
                      // green tick read as "right". Green is for the result.
                      Expanded(
                        child: Text(
                          options[i],
                          style: AppTextStyles.question.copyWith(fontSize: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  /// When each essay's source text hides (by question id), so going back to
  /// the question does not show it again.
  static final Map<String, DateTime> _sourceHidesAt = {};
  Timer? _sourceTimer;

  /// Free writing (T5): the task, the words to use, a text shown for a set
  /// time (HSK 6), a large field and the character count. A teacher marks it.
  Widget _buildEssayQuestion(PlayQuestion question) {
    final l = context.l10n;
    var showSource = false;
    if (question.sourceText.isNotEmpty) {
      final hidesAt = _sourceHidesAt.putIfAbsent(
        question.id,
        () => DateTime.now().add(Duration(
            seconds: question.sourceSeconds > 0 ? question.sourceSeconds : 600)),
      );
      final left = hidesAt.difference(DateTime.now());
      showSource = !left.isNegative;
      _sourceTimer ??= showSource
          ? Timer(left, () {
              if (mounted) setState(() {});
            })
          : null;
    }
    final count = _typedController.text.replaceAll(RegExp(r'\s'), '').runes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question.prompt,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                height: 1.5,
              ),
        ),
        if (question.keywords.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(l.playEssayUseWords,
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final k in question.keywords)
                Chip(
                  label: Text(k, style: AppTextStyles.question),
                  backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                ),
            ],
          ),
        ],
        if (question.sourceText.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            child: showSource
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.playEssaySourceShown,
                          style: TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      Text(question.sourceText,
                          style: AppTextStyles.question.copyWith(height: 1.6)),
                    ],
                  )
                : Text(l.playEssaySourceHidden,
                    style: TextStyle(color: AppColors.textSecondary)),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _typedController,
          enabled: widget.enabled,
          minLines: 6,
          maxLines: 14,
          style: AppTextStyles.question.copyWith(fontSize: 20, height: 1.6),
          onChanged: (v) {
            _typed(v);
            setState(() {});
          },
          decoration: InputDecoration(
            hintText: l.playEssayHint,
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 6),
        Text(l.playEssayCount(count),
            textAlign: TextAlign.end,
            style: TextStyle(color: AppColors.textSecondary)),
      ],
    );
  }

  /// Type the hanzi: the sentence with a gap and its pinyin hint. Type the
  /// pinyin: the hanzi to write. Picture sentence: the picture (if any) and
  /// the keyword to use.
  Widget _buildTypedQuestion(PlayQuestion question) {
    final l = context.l10n;
    if (question.type == ExerciseType.essay) return _buildEssayQuestion(question);
    if (question.type == ExerciseType.fillBlanks) {
      return _buildFillBlanksQuestion(question);
    }
    final isPinyin = question.type == ExerciseType.typePinyin;
    final isPicture = question.type == ExerciseType.pictureSentence;
    final hint = question.keyword;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isPinyin) ...[
          Text(l.playPinyinPrompt,
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
        ],
        Text(
          isPicture ? l.exercisePlayPictureSentencePrompt : question.prompt,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
                height: 1.5,
                fontSize: isPinyin ? 34 : null,
              ),
        ),
        if (hint.isNotEmpty) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.teal.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                hint,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.teal,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _typedController,
          autofocus: _keyboardFits,
          enabled: widget.enabled,
          maxLines: isPicture ? 3 : 1,
          style: AppTextStyles.question.copyWith(fontSize: 22),
          onChanged: _typed,
          onSubmitted: (_) => widget.onSubmitted?.call(),
          decoration: InputDecoration(
            hintText: isPinyin
                ? 'nǐ hǎo / ni3 hao3'
                : isPicture
                    ? '用这个词写一个句子…'
                    : '写汉字…',
            helperText: isPinyin ? l.playPinyinHelper : null,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildMatchingQuestion(PlayQuestion question, List<String> options) {
    final l = context.l10n;
    final isWide = MediaQuery.sizeOf(context).width >= 640;

    Widget promptCard() => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                question.type == ExerciseType.readingCloze
                    ? l.exercisePlayClozeLabel
                    : l.exercisePlayPromptLabel,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                question.prompt,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                      height: 1.4,
                    ),
              ),
            ],
          ),
        );

    Widget answersCard() => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.exercisePlayChooseResponse,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              if (question.hasPictureOptions)
                _buildPictureOptions(question)
              else
                ...List.generate(options.length, (index) {
                  final selected = _selectedIndex == index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      onTap: () => _selectAnswer(index),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: selected
                              ? Border.all(color: AppColors.teal, width: 2)
                              : null,
                        ),
                        child: Row(
                          children: [
                            OptionLetter(
                              index: index,
                              selected: selected,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                options[index],
                                style: AppTextStyles.question,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: promptCard()),
          const SizedBox(width: 16),
          Expanded(child: answersCard()),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        promptCard(),
        const SizedBox(height: 16),
        answersCard(),
      ],
    );
  }

  /// Picture choices (HSK listening part 1): lettered pictures, tap one.
  Widget _buildPictureOptions(PlayQuestion question) {
    final l = context.l10n;
    final urls = question.optionImageUrls;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.exercisePlayPickPicture,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 10),
        // Two pictures a row on a phone (owner 2026-12-16: one per row meant
        // scrolling past big pictures while the recording plays once).
        LayoutBuilder(builder: (context, box) {
          final tile = box.maxWidth >= 3 * 168 + 24
              ? 168.0
              : ((box.maxWidth - 12) / 2).clamp(100.0, 220.0);
          final picture = (tile - 28).clamp(72.0, 120.0);
          return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(question.options.length, (i) {
            final selected = _selectedIndex == i;
            final url = i < urls.length ? urls[i] : '';
            return SizedBox(
              width: tile,
              child: AppCard(
                onTap: () => _selectAnswer(i),
                padding: const EdgeInsets.all(8),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? AppColors.teal : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    children: [
                      if (url.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            url,
                            height: picture,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => SizedBox(
                              height: picture,
                              child: Icon(Icons.broken_image_outlined,
                                  color: AppColors.textSecondary),
                            ),
                          ),
                        )
                      else
                        SizedBox(height: picture),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OptionLetter(index: i, selected: selected, size: 28),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        );
        }),
      ],
    );
  }

  Widget _buildComposeList() {
    final l = context.l10n;
    final order = _composeOrder;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: order.isEmpty
              ? Text(
                  l.exercisePlayComposeEmpty,
                  style: TextStyle(color: AppColors.textSecondary),
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(order.length, (index) {
                    return InputChip(
                      label: Text(order[index]),
                      labelStyle: AppTextStyles.question,
                      onPressed: () => _removeComposeSegment(index),
                      onDeleted: () => _removeComposeSegment(index),
                      deleteIconColor: AppColors.teal,
                      backgroundColor: AppColors.teal.withValues(alpha: 0.08),
                      side: BorderSide(color: AppColors.border),
                    );
                  }),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          l.exercisePlayWordBank,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _composeBank.map((segment) {
            return ActionChip(
              label: Text(segment),
              labelStyle: AppTextStyles.question,
              onPressed: () => _addComposeSegment(segment),
              backgroundColor: AppColors.surface,
              side: BorderSide(color: AppColors.border),
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// "A", "B"… box in front of a choice.
class OptionLetter extends StatelessWidget {
  const OptionLetter({
    super.key,
    required this.index,
    required this.selected,
    required this.size,
  });

  final int index;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.teal.withValues(alpha: 0.15)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected ? AppColors.teal : AppColors.border,
        ),
      ),
      child: Text(
        String.fromCharCode(65 + index),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: selected ? AppColors.teal : AppColors.textSecondary,
          fontSize: size >= 32 ? 15 : 14,
        ),
      ),
    );
  }
}

/// The shuffled order of a question's choices (tests read it).
abstract final class QuestionAnswerViewOrders {
  static List<int> order(String questionId, List<String> options) =>
      _QuestionAnswerViewState.choiceOrder(questionId, options);

  /// The choices speak about each other by letter: shown as printed, with
  /// their letters in the review too.
  static bool keeps(List<String> options) =>
      _QuestionAnswerViewState.namesLetters(options);

  /// The choice shown in [position] (0 = A / 1) of [q], or null when the
  /// question has no choice there (typed and word-order questions).
  static int? indexAt(PlayQuestion q, int position) {
    if (q.isCompose || q.isTyped) return null;
    final count = q.options.length;
    if (position < 0 || position >= count) return null;
    // Picture choices and the word bank are shown in their own order.
    if (q.usesWordBank || q.hasPictureOptions) return position;
    return order(q.id, q.options)[position];
  }
}

/// A question picture that did not load: say so, so the student asks the
/// teacher instead of answering without it.
class ImageFailedNote extends StatelessWidget {
  const ImageFailedNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.l10n.playImageFailed,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
