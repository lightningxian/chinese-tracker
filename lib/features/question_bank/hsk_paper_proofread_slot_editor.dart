part of 'hsk_paper_proofread_screen.dart';

/// One question slot, every field editable in place.
class _SlotEditor extends StatefulWidget {
  const _SlotEditor({super.key, required this.slot});

  final HskSlot slot;

  @override
  State<_SlotEditor> createState() => _SlotEditorState();
}

class _SlotEditorState extends State<_SlotEditor> {
  late final _prompt = TextEditingController(text: widget.slot.prompt);
  late final _options =
      TextEditingController(text: widget.slot.options.join('\n'));
  late final _segments =
      TextEditingController(text: widget.slot.segments.join(' / '));
  late final _keyword = TextEditingController(text: widget.slot.keyword);
  late final _accepted = TextEditingController(text: widget.slot.accepted.join(' / '));
  late final _blankAnswers =
      TextEditingController(text: widget.slot.accepted.join('\n'));

  @override
  void dispose() {
    _prompt.dispose();
    _options.dispose();
    _segments.dispose();
    _keyword.dispose();
    _accepted.dispose();
    _blankAnswers.dispose();
    super.dispose();
  }

  void _changed() =>
      context.read<HskPaperProofreadViewModel>().changed(widget.slot);

  String _doubtName(AppLocalizations l, String doubt) => switch (doubt) {
        HskSlot.doubtTones => l.paperFlagTones,
        HskSlot.doubtSplit => l.paperFlagSplit,
        HskSlot.doubtGap => l.paperFlagGap,
        HskSlot.doubtForm => l.paperFlagForm,
        HskSlot.doubtMarks => l.paperFlagMarks,
        HskSlot.doubtLevel => l.paperFlagLevel(
            widget.slot.paperLevel ?? 0, widget.slot.unknownCharacters.join(' ')),
        _ => l.paperFlagGarbled,
      };

  String _formName(AppLocalizations l, String form) => switch (form) {
        HskForm.picture => l.paperFormPicture,
        HskForm.trueFalse => l.paperFormTrueFalse,
        HskForm.matching => l.paperFormMatching,
        HskForm.wordBank => l.paperFormWordBank,
        HskForm.reorder => l.paperFormReorder,
        HskForm.pinyinChar => l.paperFormPinyinChar,
        HskForm.sentenceWithWord => l.paperFormSentenceWithWord,
        HskForm.open => l.paperFormOpen,
        HskForm.fillBlanks => l.paperFormFillBlanks,
        _ => l.paperFormChoice,
      };

  /// The page this question's pictures are cut from: its picture page, else
  /// the page it was read from.
  int get _picturePage {
    final s = widget.slot;
    final pages = context.read<HskPaperProofreadViewModel>().pages.length;
    if (s.picturePage >= 1 && s.picturePage <= pages) return s.picturePage;
    if (s.page >= 1 && s.page <= pages) return s.page;
    return pages >= 1 ? 1 : 0;
  }

  Future<void> _editBoxes() async {
    final vm = context.read<HskPaperProofreadViewModel>();
    final number = _picturePage;
    if (number < 1) return;
    final page = vm.pages[number - 1];
    final s = widget.slot;
    final boxes = await showDialog<List<PixelBox>>(
      context: context,
      builder: (_) => _BoxEditorDialog(
          page: page,
          // An older picture question with none: start from the page's.
          initial: s.pictures.isNotEmpty || s.form != HskForm.picture || s.wantPictures > 0
              ? s.pictures
              : vm.boxesFor(page)),
    );
    if (boxes != null && mounted) setState(() => vm.setSlotPictures(s, number, boxes));
  }

  Future<void> _deleteQuestion() async {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    var renumber = false;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(l.paperDeleteQuestionTitle(widget.slot.number)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.paperDeleteQuestionBody),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: renumber,
                onChanged: (v) => setInner(() => renumber = v == true),
                title: Text(l.paperRenumberAfter),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.commonCancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.paperDeleteQuestion),
            ),
          ],
        ),
      ),
    );
    if (go == true) vm.removeSlot(widget.slot, renumber: renumber);
  }

  Future<void> _changeNumber() async {
    final l = context.l10n;
    final vm = context.read<HskPaperProofreadViewModel>();
    final field = TextEditingController(text: '${widget.slot.number}');
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) {
          void apply() {
            final n = int.tryParse(field.text.trim());
            if (n != null && vm.setNumber(widget.slot, n)) {
              Navigator.pop(ctx);
            } else {
              setInner(() => error = l.paperNumberTaken(n ?? 0));
            }
          }

          return AlertDialog(
            title: Text(l.paperChangeNumber),
            content: TextField(
              controller: field,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l.paperNumberLabel,
                errorText: error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => apply(),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.commonCancel)),
              FilledButton(onPressed: apply, child: Text(l.commonOk)),
            ],
          );
        },
      ),
    );
    // The field is left to the garbage collector: the dialog may still be
    // closing when this returns.
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.slot;
    final doubt = s.checked ? null : s.doubt;
    InputDecoration deco(String label, {String? helper}) => InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 3,
          border: const OutlineInputBorder(),
          isDense: true,
        );
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${s.number}.',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                  fontSize: 16,
                ),
              ),
              DropdownButton<String>(
                value: s.form,
                isDense: true,
                items: [
                  for (final f in HskForm.all)
                    DropdownMenuItem(value: f, child: Text(_formName(l, f))),
                ],
                onChanged: (f) {
                  if (f == null) return;
                  setState(() {
                    s.form = f;
                    s.oddForm = false;
                  });
                  _changed();
                },
              ),
              if (s.missing) _Flag(text: l.paperFlagMissing),
              if (s.unsure) _Flag(text: l.paperFlagUnsure),
              if (s.optionsIncomplete) _Flag(text: l.paperFlagOptions),
              if (doubt != null) _Flag(text: _doubtName(l, doubt)),
              if (!s.missing &&
                  !s.unsure &&
                  !s.optionsIncomplete &&
                  doubt == null &&
                  s.flagged)
                _Flag(text: l.paperFlagIncomplete),
              if (s.page >= 1)
                Text(
                  l.paperPageShort(s.page),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              if (s.form != HskForm.sentenceWithWord && s.form != HskForm.open)
                _AnswerChip(slot: s),
              if (s.missing || s.unsure || doubt != null)
                TextButton(
                  onPressed: () {
                    s.checked = true;
                    _changed();
                  },
                  child: Text(l.paperLooksRight),
                ),
              // Owner 2026-12-02: add, remove and renumber questions.
              // A label, not only "…": the owner did not find it (2026-12-02).
              PopupMenuButton<String>(
                tooltip: l.paperQuestionMenu,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_note, size: 18, color: AppColors.navy),
                      const SizedBox(width: 4),
                      Text(l.paperQuestionMenuButton,
                          style: TextStyle(color: AppColors.navy, fontSize: 13)),
                      Icon(Icons.arrow_drop_down, size: 18, color: AppColors.navy),
                    ],
                  ),
                ),
                onSelected: (v) {
                  final vm = context.read<HskPaperProofreadViewModel>();
                  switch (v) {
                    case 'add':
                      vm.addSlotAfter(s);
                    case 'number':
                      _changeNumber();
                    case 'delete':
                      _deleteQuestion();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'add',
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.add),
                      title: Text(l.paperAddQuestionAfter),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'number',
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.pin_outlined),
                      title: Text(l.paperChangeNumber),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.delete_outline, color: AppColors.error),
                      title: Text(l.paperDeleteQuestion,
                          style: TextStyle(color: AppColors.error)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (s.section.isNotEmpty)
            Text(s.section,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          // Owner 2026-12-02: every question may have pictures (a picture
          // choice its A, B, C…; a true/false or writing question its own).
          _PicturesRow(
            slot: s,
            page: _picturePage,
            onEdit: _editBoxes,
            onPage: (p) => setState(() => context
                .read<HskPaperProofreadViewModel>()
                .setSlotPictures(s, p, const [])),
            onRemove: () => setState(() => context
                .read<HskPaperProofreadViewModel>()
                .setSlotPictures(s, _picturePage, const [])),
          ),
          const SizedBox(height: 8),
          if (s.form == HskForm.picture) ...[
            if (s.skill != 'listening' || s.prompt.trim().isNotEmpty) ...[
              TextField(
                controller: _prompt,
                minLines: 1,
                maxLines: 4,
                decoration: deco(l.paperPrompt),
                onChanged: (v) {
                  s.prompt = v;
                  _changed();
                },
              ),
              const SizedBox(height: 8),
            ],
            _LetterAnswer(slot: s, count: s.pictures.length),
          ] else ...[
            if (s.form != HskForm.reorder)
              TextField(
                controller: _prompt,
                minLines: 1,
                maxLines: 6,
                decoration: deco(l.paperPrompt),
                onChanged: (v) {
                  s.prompt = v;
                  _changed();
                },
              ),
            if (s.form == HskForm.choice) ...[
              const SizedBox(height: 8),
              _ChoiceRows(key: ValueKey('choices-${s.number}'), slot: s),
            ],
            if (s.form == HskForm.fillBlanks) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _blankAnswers,
                minLines: 2,
                maxLines: 8,
                decoration: deco(
                  l.paperBlankAnswers(s.blankCount),
                  helper: l.paperBlankAnswersHint,
                ),
                onChanged: (v) {
                  setState(() => s.accepted = v
                      .split('\n')
                      .map((a) => a.trim())
                      .where((a) => a.isNotEmpty)
                      .toList());
                  _changed();
                },
              ),
            ],
            if (s.form == HskForm.matching || s.form == HskForm.wordBank) ...[
              const SizedBox(height: 8),
              _LetterAnswer(
                slot: s,
                count: context.watch<HskPaperProofreadViewModel>().sharedOptions(s).length,
              ),
            ],
            if (s.form == HskForm.trueFalse) ...[
              const SizedBox(height: 8),
              _TrueFalseAnswer(slot: s),
            ],
            if (s.form == HskForm.reorder) ...[
              TextField(
                controller: _segments,
                decoration: deco(l.paperSegments, helper: l.paperSegmentsHint),
                onChanged: (v) {
                  s.segments = v
                      .split('/')
                      .map((w) => w.trim())
                      .where((w) => w.isNotEmpty)
                      .toList();
                  s.orderSet = false;
                  _changed();
                },
              ),
            ],
            if (s.form == HskForm.reorder) ...[
              const SizedBox(height: 8),
              _OrderAnswer(
                key: ValueKey('order-${s.number}-${s.segments.join('|')}'),
                slot: s,
                onOrdered: (words) {
                  _segments.text = words.join(' / ');
                  setState(() {
                    s.segments = words;
                    s.orderSet = true;
                  });
                  _changed();
                },
              ),
            ],
            if (s.form == HskForm.pinyinChar ||
                s.form == HskForm.sentenceWithWord) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _keyword,
                decoration: deco(
                  s.form == HskForm.pinyinChar ? l.paperPinyin : l.paperKeyword,
                  helper: s.form == HskForm.pinyinChar ? l.paperPinyinHint : null,
                ),
                onChanged: (v) {
                  // `guan1` → `guān` (Build 1C, Must 5).
                  if (s.form == HskForm.pinyinChar &&
                      RegExp(r'[a-zA-Zü:][0-5]').hasMatch(v)) {
                    final marked = PinyinTones.fromNumbers(v);
                    _keyword.value = TextEditingValue(
                      text: marked,
                      selection: TextSelection.collapsed(offset: marked.length),
                    );
                    v = marked;
                  }
                  setState(() => s.keyword = v);
                  _changed();
                },
              ),
              if (s.form == HskForm.pinyinChar &&
                  PinyinTones.syllables(s.keyword).isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (final (i, syl) in PinyinTones.syllables(s.keyword).indexed)
                      _ToneButtons(
                        syllable: syl,
                        onTone: (tone) {
                          final next = PinyinTones.setTone(s.keyword, i, tone);
                          _keyword.text = next;
                          setState(() => s.keyword = next);
                          _changed();
                        },
                      ),
                  ],
                ),
              ],
              if (s.form == HskForm.pinyinChar) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _accepted,
                  decoration: deco(l.paperCharAnswer, helper: l.paperCharAnswerHint),
                  onChanged: (v) {
                    setState(() => s.accepted = v
                        .split(RegExp(r'[/,，、]'))
                        .map((a) => a.trim())
                        .where((a) => a.isNotEmpty)
                        .toList());
                    _changed();
                  },
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Owner 2026-12-02: the pictures of one question: how many, the page they
/// are cut from, and buttons to draw, redraw or remove them.
class _PicturesRow extends StatelessWidget {
  const _PicturesRow({
    required this.slot,
    required this.page,
    required this.onEdit,
    required this.onPage,
    required this.onRemove,
  });

  final HskSlot slot;
  final int page;
  final VoidCallback onEdit;
  final ValueChanged<int> onPage;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pages = context.read<HskPaperProofreadViewModel>().pages.length;
    final none = slot.pictures.isEmpty;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Icons.image_outlined, size: 18, color: AppColors.textSecondary),
        Text(
          none
              ? (slot.form == HskForm.picture ? l.paperPictures(0, page) : l.paperNoPicture)
              : l.paperPictures(slot.pictures.length, page),
          style: TextStyle(
            color: none && slot.form == HskForm.picture
                ? AppColors.chipAmberFg
                : AppColors.textSecondary,
            fontSize: 13,
          ),
        ),
        if (pages > 1)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.paperPicturesOnPage,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(width: 6),
              DropdownButton<int>(
                value: page.clamp(1, pages),
                isDense: true,
                items: [
                  for (var p = 1; p <= pages; p++)
                    DropdownMenuItem(value: p, child: Text(l.paperPageShort(p))),
                ],
                onChanged: (p) {
                  if (p != null && p != page) onPage(p);
                },
              ),
            ],
          ),
        OutlinedButton.icon(
          onPressed: page < 1 ? null : onEdit,
          icon: Icon(none ? Icons.add_photo_alternate_outlined : Icons.crop_free, size: 18),
          label: Text(none ? l.paperAddPicture : l.paperEditBoxes),
        ),
        if (!none)
          TextButton.icon(
            onPressed: onRemove,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            icon: const Icon(Icons.hide_image_outlined, size: 18),
            label: Text(l.paperRemovePictures),
          ),
      ],
    );
  }
}

/// The four tones of one syllable as buttons (`ā á ǎ à`); the one in use is
/// filled.
class _ToneButtons extends StatelessWidget {
  const _ToneButtons({required this.syllable, required this.onTone});

  final String syllable;
  final ValueChanged<int> onTone;

  @override
  Widget build(BuildContext context) {
    final (base, current) = PinyinTones.split(syllable);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var t = 1; t <= 4; t++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: t == current
                ? FilledButton(
                    onPressed: () => onTone(t),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(PinyinTones.mark(base, t)),
                  )
                : OutlinedButton(
                    onPressed: () => onTone(t),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(PinyinTones.mark(base, t)),
                  ),
          ),
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.chipAmberBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.chipAmberFg,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}
