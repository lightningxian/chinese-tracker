part of 'hsk_paper_proofread_screen.dart';

/// "Answer: B" (green) or "No answer yet" (amber) beside the number.
class _AnswerChip extends StatelessWidget {
  const _AnswerChip({required this.slot});
  final HskSlot slot;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final i = slot.correctIndex;
    final String? answer = switch (slot.form) {
      HskForm.reorder => slot.orderSet ? slot.segments.join() : null,
      HskForm.pinyinChar => slot.accepted.where((a) => a.trim().isNotEmpty).firstOrNull,
      HskForm.fillBlanks => slot.answered ? slot.accepted.join(' · ') : null,
      HskForm.trueFalse => i == null ? null : (i == 0 ? '✓' : '✗'),
      _ => i == null ? null : _letter(i),
    };
    final text = answer == null ? l.paperNoAnswer : l.paperAnswerIs(answer);
    final color = answer == null ? AppColors.chipAmberFg : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
    );
  }
}

/// Owner 2026-11-24: the choices of a question as rows, the right one
/// ticked, like a multiple-choice question.
class _ChoiceRows extends StatefulWidget {
  const _ChoiceRows({super.key, required this.slot});
  final HskSlot slot;

  @override
  State<_ChoiceRows> createState() => _ChoiceRowsState();
}

class _ChoiceRowsState extends State<_ChoiceRows> {
  late final List<TextEditingController> _rows = [
    for (final o in widget.slot.options) TextEditingController(text: o),
  ];

  @override
  void dispose() {
    for (final c in _rows) {
      c.dispose();
    }
    super.dispose();
  }

  void _push() {
    final vm = context.read<HskPaperProofreadViewModel>();
    widget.slot.options = [for (final c in _rows) c.text.trim()];
    widget.slot.optionsIncomplete = false;
    vm.changed(widget.slot);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    final s = widget.slot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.paperChoicesTick, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Checkbox(
                  value: s.correctIndex == i,
                  onChanged: (v) => setState(() => vm.setAnswer(s, v == true ? i : null)),
                ),
                SizedBox(
                  width: 22,
                  child: Text(_letter(i), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
                Expanded(
                  child: TextField(
                    controller: _rows[i],
                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                    onChanged: (_) => _push(),
                  ),
                ),
                IconButton(
                  tooltip: l.paperRemoveChoice,
                  onPressed: () => setState(() {
                    _rows.removeAt(i).dispose();
                    if (s.correctIndex == i) {
                      s.correctIndex = null;
                    } else if ((s.correctIndex ?? -1) > i) {
                      s.correctIndex = s.correctIndex! - 1;
                    }
                    _push();
                  }),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _rows.add(TextEditingController());
              _push();
            }),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l.paperAddChoice),
          ),
        ),
      ],
    );
  }
}

/// Owner 2026-11-24: the shared lettered list of a matching (or word-bank)
/// block, once, like on the paper; each question then picks its letter.
class _SharedChoicesCard extends StatefulWidget {
  const _SharedChoicesCard({super.key, required this.slot});
  final HskSlot slot;

  @override
  State<_SharedChoicesCard> createState() => _SharedChoicesCardState();
}

class _SharedChoicesCardState extends State<_SharedChoicesCard> {
  late final List<TextEditingController> _rows = [
    for (final o in context.read<HskPaperProofreadViewModel>().sharedOptions(widget.slot))
      TextEditingController(text: o),
  ];

  @override
  void dispose() {
    for (final c in _rows) {
      c.dispose();
    }
    super.dispose();
  }

  void _push() => context
      .read<HskPaperProofreadViewModel>()
      .setSharedOptions(widget.slot, [for (final c in _rows) c.text.trim()]);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.slot;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.paperSharedChoices, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (s.section.isNotEmpty)
            Text(s.section, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          for (var i = 0; i < _rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(_letter(i),
                        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.teal)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _rows[i],
                      decoration:
                          const InputDecoration(isDense: true, border: OutlineInputBorder()),
                      onChanged: (_) => _push(),
                    ),
                  ),
                  IconButton(
                    tooltip: l.paperRemoveChoice,
                    onPressed: () => setState(() {
                      _rows.removeAt(i).dispose();
                      _push();
                    }),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _rows.add(TextEditingController());
                _push();
              }),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l.paperAddChoice),
            ),
          ),
        ],
      ),
    );
  }
}

/// The right letter of a picture or shared-list question.
class _LetterAnswer extends StatelessWidget {
  const _LetterAnswer({required this.slot, required this.count});
  final HskSlot slot;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    return Row(
      children: [
        Text(l.paperRightAnswer, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < count; i++)
                ChoiceChip(
                  label: Text(_letter(i)),
                  selected: slot.correctIndex == i,
                  onSelected: (v) => vm.setAnswer(slot, v ? i : null),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrueFalseAnswer extends StatelessWidget {
  const _TrueFalseAnswer({required this.slot});
  final HskSlot slot;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    return Row(
      children: [
        Text(l.paperRightAnswer, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        ChoiceChip(
          label: const Text('✓'),
          selected: slot.correctIndex == 0,
          onSelected: (v) => vm.setAnswer(slot, v ? 0 : null),
        ),
        const SizedBox(width: 6),
        ChoiceChip(
          label: const Text('✗'),
          selected: slot.correctIndex == 1,
          onSelected: (v) => vm.setAnswer(slot, v ? 1 : null),
        ),
      ],
    );
  }
}

/// Owner 2026-11-24: word order: tap the words in the right order; the
/// order becomes the answer (the player shuffles them for students).
class _OrderAnswer extends StatefulWidget {
  const _OrderAnswer({super.key, required this.slot, required this.onOrdered});
  final HskSlot slot;
  final ValueChanged<List<String>> onOrdered;

  @override
  State<_OrderAnswer> createState() => _OrderAnswerState();
}

class _OrderAnswerState extends State<_OrderAnswer> {
  final List<int> _picked = [];

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final words = widget.slot.segments;
    if (words.length < 2) return const SizedBox.shrink();
    final done = widget.slot.orderSet && _picked.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(l.paperRightOrder, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                done ? l.paperOrderDone : l.paperOrderHint,
                style: TextStyle(
                    fontSize: 12, color: done ? AppColors.success : AppColors.textSecondary),
              ),
            ),
            if (_picked.isNotEmpty)
              TextButton(
                onPressed: () => setState(_picked.clear),
                child: Text(l.paperOrderReset),
              ),
          ],
        ),
        if (_picked.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              [for (final i in _picked) words[i]].join(),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.teal, fontSize: 16),
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < words.length; i++)
              ActionChip(
                label: Text(words[i]),
                onPressed: _picked.contains(i)
                    ? null
                    : () {
                        setState(() => _picked.add(i));
                        if (_picked.length == words.length) {
                          final ordered = [for (final k in _picked) words[k]];
                          _picked.clear();
                          widget.onOrdered(ordered);
                        }
                      },
              ),
          ],
        ),
      ],
    );
  }
}
