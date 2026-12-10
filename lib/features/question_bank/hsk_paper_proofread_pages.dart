part of 'hsk_paper_proofread_screen.dart';

/// Standard Course (owner 2026-11-25): the textbook dialogues and new words
/// the reader found, shown to the students while they answer. Folded until
/// opened; the admin corrects it here before saving.
class _ContextCard extends StatefulWidget {
  const _ContextCard({required this.draft});

  final HskPaperDraft draft;

  @override
  State<_ContextCard> createState() => _ContextCardState();
}

class _ContextCardState extends State<_ContextCard> {
  late final _text = TextEditingController(text: widget.draft.context);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final empty = widget.draft.context.trim().isEmpty;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        leading: Icon(Icons.menu_book_outlined, color: AppColors.navy),
        title: Text(
          l.paperContextTitle,
          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy),
        ),
        subtitle: Text(
          empty ? l.paperContextEmpty : l.paperContextLines(
              widget.draft.context.trim().split('\n').length),
          style: TextStyle(
            fontSize: 12,
            color: empty ? AppColors.chipAmberFg : AppColors.textSecondary,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          TextField(
            controller: _text,
            minLines: 8,
            maxLines: 24,
            decoration: InputDecoration(
              helperText: l.paperContextHint,
              helperMaxLines: 3,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) {
              context.read<HskPaperProofreadViewModel>().setContext(v);
              if (v.trim().isEmpty != empty) setState(() {});
            },
          ),
        ],
      ),
    );
  }
}

/// "Listening 40 of 40 · … · to check: n · not read: 12, 27".
class _CountsBar extends StatelessWidget {
  const _CountsBar({required this.draft});

  final HskPaperDraft draft;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.watch<HskPaperProofreadViewModel>();
    String skillName(String s) => switch (s) {
          'listening' => l.testsSkillListening,
          'writing' => l.testsSkillWriting,
          _ => l.testsSkillReading,
        };
    final skills = draft.expected.isEmpty
        ? {for (final s in draft.slots) s.skill: 0}.keys.toList()
        : draft.expected.keys.toList();
    final flagged = draft.flagged.length;
    final missing = draft.missingNumbers;
    return Material(
      color: AppColors.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              [
                if (draft.standardCourse)
                  '${l.exerciseCategoryStandardCourse}${draft.level == null ? '' : ' ${draft.level}'}'
                else if (draft.level != null)
                  'HSK ${draft.level}',
                if (draft.code.isNotEmpty) draft.code,
              ].join(' · '),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy),
            ),
            for (final skill in skills)
              _CountChip(
                label: l.paperCountOf(
                  skillName(skill),
                  draft.countFor(skill),
                  draft.expected[skill] ?? draft.countFor(skill),
                ),
                ok: draft.expected[skill] == null ||
                    draft.expected[skill] == draft.countFor(skill),
              ),
            FilterChip(
              selected: vm.onlyFlagged,
              onSelected: vm.setOnlyFlagged,
              label: Text(l.paperToCheck(flagged)),
            ),
            if (missing.isNotEmpty)
              Text(
                l.paperNotRead(missing.join(', ')),
                style: TextStyle(color: AppColors.chipAmberFg, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label, required this.ok});

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: ok ? AppColors.chipGreenBg : AppColors.chipAmberBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: ok ? AppColors.chipGreenFg : AppColors.chipAmberFg,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// The page picture with a page picker; picture boxes drawn on it. Owner
/// 2026-11-24: on a wide screen the pages are a column of thumbnails beside
/// the picture (like a PDF viewer), with previous / next buttons.
class _PageView extends StatelessWidget {
  const _PageView({required this.page, required this.wide});

  final PaperPage page;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vm = context.watch<HskPaperProofreadViewModel>();
    bool flagged(int n) => vm.draft.flagged.any((s) => s.page == n);
    final picture = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: l.paperPrevPage,
                onPressed: vm.selectedPage > 1 ? () => vm.nextPage(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Text(l.paperPageOf(vm.selectedPage, vm.pages.length),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(
                tooltip: l.paperNextPage,
                onPressed: vm.selectedPage < vm.pages.length ? () => vm.nextPage(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Expanded(
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(child: _BoxedPage(page: page, boxes: vm.boxesFor(page))),
          ),
        ),
      ],
    );
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 104,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              itemCount: vm.pages.length,
              itemBuilder: (context, i) {
                final p = vm.pages[i];
                final selected = !vm.onlyFlagged && p.number == vm.selectedPage;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => vm.showPage(p.number),
                    borderRadius: BorderRadius.circular(6),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: selected ? AppColors.teal : AppColors.border,
                              width: selected ? 3 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: AspectRatio(
                            aspectRatio: p.width / p.height,
                            child: Image.memory(p.png,
                                fit: BoxFit.fill, gaplessPlayback: true, cacheWidth: 160),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (flagged(p.number))
                              Padding(
                                padding: const EdgeInsets.only(right: 3),
                                child: Icon(Icons.error_outline,
                                    size: 13, color: AppColors.chipAmberFg),
                              ),
                            Text('${p.number}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                                  color: selected ? AppColors.teal : AppColors.textSecondary,
                                )),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          VerticalDivider(width: 1, color: AppColors.border),
          Expanded(child: picture),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            children: [
              for (final p in vm.pages)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(l.paperPageShort(p.number)),
                    selected: !vm.onlyFlagged && p.number == vm.selectedPage,
                    avatar: flagged(p.number)
                        ? Icon(Icons.error_outline,
                            size: 16, color: AppColors.chipAmberFg)
                        : null,
                    onSelected: (_) => vm.showPage(p.number),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: picture),
      ],
    );
  }
}

/// A page image with numbered rectangles over it.
class _BoxedPage extends StatelessWidget {
  const _BoxedPage({required this.page, required this.boxes, this.selected});

  final PaperPage page;
  final List<PixelBox> boxes;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: page.width / page.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final k = c.maxWidth / page.width;
          return Stack(
            children: [
              Positioned.fill(
                child: Image.memory(page.png, fit: BoxFit.fill, gaplessPlayback: true),
              ),
              for (var i = 0; i < boxes.length; i++)
                Positioned(
                  left: boxes[i].x0 * k,
                  top: boxes[i].y0 * k,
                  width: boxes[i].width * k,
                  height: boxes[i].height * k,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: i == selected ? AppColors.error : AppColors.teal,
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.topLeft,
                      child: Container(
                        color: i == selected ? AppColors.error : AppColors.teal,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          String.fromCharCode(65 + i),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Redraw the picture boxes of a page: drag on the page to draw a box,
/// tap a box's letter to select it, delete the selected one.
class _BoxEditorDialog extends StatefulWidget {
  const _BoxEditorDialog({required this.page, required this.initial});

  final PaperPage page;
  final List<PixelBox> initial;

  @override
  State<_BoxEditorDialog> createState() => _BoxEditorDialogState();
}

class _BoxEditorDialogState extends State<_BoxEditorDialog> {
  static String _boxSig(List<PixelBox> b) =>
      b.map((x) => '${x.x0},${x.y0},${x.width},${x.height}').join(';');

  late List<PixelBox> _boxes = [...widget.initial];
  int? _selected;
  Offset? _start;
  Offset? _end;

  PixelBox? _drawn(double k) {
    final a = _start, b = _end;
    if (a == null || b == null) return null;
    final box = PixelBox(
      (a.dx < b.dx ? a.dx : b.dx) ~/ k,
      (a.dy < b.dy ? a.dy : b.dy) ~/ k,
      (a.dx > b.dx ? a.dx : b.dx) ~/ k,
      (a.dy > b.dy ? a.dy : b.dy) ~/ k,
    );
    return box.width > 10 && box.height > 10 ? box : null;
  }

  @override
  Widget build(BuildContext context) =>
      DiscardGuard(isDirty: () => _boxSig(_boxes) != _boxSig(widget.initial), child: _buildEditor(context));

  Widget _buildEditor(BuildContext context) {
    final l = context.l10n;
    final page = widget.page;
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * 0.8).clamp(280.0, 820.0);
    return AlertDialog(
      title: Text(l.paperEditBoxesTitle(page.number)),
      content: SizedBox(
        width: width,
        height: (size.height * 0.75).clamp(300.0, 1000.0),
        child: Column(
          children: [
            Text(l.paperEditBoxesHint,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final k = c.maxWidth / page.width;
                    final drawn = _drawn(k);
                    return GestureDetector(
                      onPanStart: (d) => setState(() {
                        _start = d.localPosition;
                        _end = d.localPosition;
                      }),
                      onPanUpdate: (d) => setState(() => _end = d.localPosition),
                      onPanEnd: (_) => setState(() {
                        final box = _drawn(k);
                        if (box != null) {
                          if (_selected != null) {
                            _boxes[_selected!] = box;
                          } else {
                            _boxes.add(box);
                          }
                          _boxes = PaperImageOps.readingOrder(_boxes);
                          _selected = null;
                        }
                        _start = null;
                        _end = null;
                      }),
                      onTapUp: (d) {
                        final p = d.localPosition;
                        final hit = _boxes.indexWhere((b) =>
                            p.dx >= b.x0 * k &&
                            p.dx <= b.x1 * k &&
                            p.dy >= b.y0 * k &&
                            p.dy <= b.y1 * k);
                        setState(() => _selected = hit < 0 ? null : hit);
                      },
                      child: _BoxedPage(
                        page: page,
                        boxes: [..._boxes, if (drawn != null) drawn],
                        selected: _selected,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _selected == null
              ? null
              : () => setState(() {
                    _boxes.removeAt(_selected!);
                    _selected = null;
                  }),
          icon: const Icon(Icons.delete_outline),
          label: Text(l.paperDeleteBox),
        ),
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _boxes),
          child: Text(l.paperUseBoxes(_boxes.length)),
        ),
      ],
    );
  }
}
