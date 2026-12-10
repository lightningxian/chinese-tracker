part of 'hsk_paper_proofread_screen.dart';

/// ViewModel of the proofreading screen: the pages the reader saw, the
/// draft being corrected, the page on show and the save.
class HskPaperProofreadViewModel extends ChangeNotifier {
  HskPaperProofreadViewModel({
    required this.pages,
    required this.draft,
    required this.pdfBytes,
    required this.fileName,
    this.readSeconds = 0,
    this.engine = '',
  })  : startedAt = DateTime.now(),
        flaggedAtStart = draft.flagged.length {
    // Open on the first page that has something to check.
    final first = draft.flagged.where((s) => s.page >= 1).firstOrNull;
    if (first != null) selectedPage = first.page;
  }

  final List<PaperPage> pages;
  final HskPaperDraft draft;
  final Uint8List pdfBytes;
  final String fileName;

  /// When proofreading started (the report states how long it took).
  final DateTime startedAt;

  /// Build 1C (Must 6): what the proofreading record keeps.
  final int flaggedAtStart;
  final int readSeconds;
  final String engine;

  PaperProofRecord record() => PaperProofRecord(
        slots: draft.slots.length,
        flagged: flaggedAtStart,
        changed: edited.length,
        proofSeconds: DateTime.now().difference(startedAt).inSeconds,
        readSeconds: readSeconds,
        engine: engine,
        savedAt: DateTime.now(),
      );

  int selectedPage = 1;
  bool onlyFlagged = false;

  /// Owner 2026-11-24: the draft this scan is kept in (null until saved).
  String? draftId;
  bool savingDraft = false;

  Future<void> saveDraft(String byName) async {
    savingDraft = true;
    notifyListeners();
    try {
      draftId = await PaperDraftService().save(
        id: draftId,
        draft: draft,
        pages: pages,
        pdfBytes: pdfBytes,
        fileName: fileName,
        edited: edited,
        drawnBoxes: drawnBoxes,
        readSeconds: readSeconds,
        engine: engine,
        byName: byName,
      );
    } finally {
      savingDraft = false;
      notifyListeners();
    }
  }
  bool saving = false;
  String savingDetail = '';

  /// Slots the admin edited (the report counts the untouched ones).
  final Set<int> edited = {};

  /// Standard Course: the lesson text as the admin corrected it.
  void setContext(String text) {
    draft.context = text;
  }

  PaperPage get page => pages[(selectedPage - 1).clamp(0, pages.length - 1)];

  /// The slots on show, by number: every flagged one (and every one the
  /// admin already edited, so a slot does not vanish while it is being
  /// typed in) when [onlyFlagged], else the page's own.
  List<HskSlot> get visible => [
        for (final s in draft.slots)
          if (onlyFlagged
              ? s.flagged || edited.contains(s.number)
              : s.page == selectedPage ||
                  ((s.form == HskForm.picture || s.pictures.isNotEmpty) &&
                      s.picturePage == selectedPage))
            s,
      ];

  /// Slots with no page (the reader found no line and no block).
  List<HskSlot> get unplaced => [
        for (final s in draft.slots)
          if (s.page < 1 && s.form != HskForm.picture) s,
      ];

  List<int> get unsavable => HskPaperImport.unsavable(draft, pages);

  void showPage(int number) {
    selectedPage = number;
    onlyFlagged = false;
    notifyListeners();
  }

  void setOnlyFlagged(bool v) {
    onlyFlagged = v;
    notifyListeners();
  }

  /// Any change to a slot: it counts as corrected, and its reader flags
  /// (missing, unsure) are cleared because the admin has looked at it.
  void changed(HskSlot slot) {
    edited.add(slot.number);
    slot.missing = false;
    slot.unsure = false;
    notifyListeners();
  }

  /// Owner 2026-11-24: the boxes the admin drew, by page; the page preview
  /// shows these instead of the reader's first guess.
  final Map<int, List<PixelBox>> drawnBoxes = {};

  /// The picture boxes to draw on [page].
  List<PixelBox> boxesFor(PaperPage page) => drawnBoxes[page.number] ?? page.pictureBoxes;

  void nextPage(int step) {
    final n = (selectedPage + step).clamp(1, pages.length);
    if (n != selectedPage || onlyFlagged) showPage(n);
  }

  /// Owner 2026-11-24: a block of matching (or word-bank) questions shares
  /// one lettered list, shown once like on the paper.
  List<String> sharedOptions(HskSlot slot) {
    for (final s in draft.slots) {
      if (s.section == slot.section && s.form == slot.form && s.options.isNotEmpty) {
        return s.options;
      }
    }
    return slot.options;
  }

  void setSharedOptions(HskSlot slot, List<String> options) {
    for (final s in draft.slots) {
      if (s.section == slot.section && s.form == slot.form) {
        s.options = [...options];
        s.optionsIncomplete = false;
        edited.add(s.number);
      }
    }
    notifyListeners();
  }

  void setAnswer(HskSlot slot, int? index) {
    slot.correctIndex = index;
    changed(slot);
  }

  /// New picture boxes for every picture question of [pageNumber].
  void setPictures(int pageNumber, List<PixelBox> boxes) {
    drawnBoxes[pageNumber] = [...boxes];
    for (final s in draft.slots) {
      if (s.form == HskForm.picture && s.picturePage == pageNumber) {
        s.pictures = [...boxes];
        edited.add(s.number);
        s.missing = false;
        s.unsure = false;
      }
    }
    notifyListeners();
  }

  static String _sig(List<PixelBox> b) =>
      b.map((x) => '${x.x0},${x.y0},${x.width},${x.height}').join(';');

  /// Owner 2026-12-02: the pictures of one question. Picture questions that
  /// share the same set (an older scan: every picture of the page) change
  /// together; a question with its own pictures changes alone.
  void setSlotPictures(HskSlot slot, int pageNumber, List<PixelBox> boxes) {
    final before = _sig(slot.pictures);
    final shared = slot.form == HskForm.picture &&
        slot.pictures.isNotEmpty &&
        draft.slots.any((s) =>
            !identical(s, slot) &&
            s.form == HskForm.picture &&
            s.picturePage == slot.picturePage &&
            _sig(s.pictures) == before);
    if (shared && slot.picturePage == pageNumber) {
      setPictures(pageNumber, boxes);
      return;
    }
    // The page preview: what was drawn there, without this question's old
    // pictures, with its new ones.
    if (slot.picturePage >= 1 && slot.picturePage <= pages.length) {
      final old = {for (final b in slot.pictures) _sig([b])};
      final oldPage = pages[slot.picturePage - 1];
      drawnBoxes[oldPage.number] = [
        for (final b in boxesFor(oldPage))
          if (!old.contains(_sig([b]))) b,
      ];
    }
    if (pageNumber >= 1 && pageNumber <= pages.length) {
      final page = pages[pageNumber - 1];
      final have = {for (final b in boxesFor(page)) _sig([b])};
      drawnBoxes[pageNumber] = PaperImageOps.readingOrder([
        ...boxesFor(page),
        for (final b in boxes)
          if (!have.contains(_sig([b]))) b,
      ]);
    }
    slot.picturePage = pageNumber;
    slot.pictures = [...boxes];
    slot.picturesUnsure = false;
    changed(slot);
  }

  /// Runs [change] on the slots and keeps the edited marks on the same
  /// questions when their numbers move.
  void _renumbering(void Function() change, {HskSlot? alsoEdited}) {
    final marked = [
      for (final s in draft.slots)
        if (edited.contains(s.number)) s,
    ];
    change();
    edited
      ..clear()
      ..addAll([
        for (final s in marked)
          if (draft.slots.any((x) => identical(x, s))) s.number,
        if (alsoEdited != null) alsoEdited.number,
      ]);
    draft.slots.sort((a, b) => a.number.compareTo(b.number));
    draft.markOddForms();
    notifyListeners();
  }

  /// Owner 2026-12-02: a question the reader missed, after [after]; the
  /// numbers from the new one on move up by one when they are taken.
  HskSlot addSlotAfter(HskSlot after) {
    final number = after.number + 1;
    final slot = HskSlot(
      number: number,
      skill: after.skill,
      section: after.section,
      form: after.form,
      page: after.page,
      picturePage: after.picturePage,
      options: after.form == HskForm.matching || after.form == HskForm.wordBank
          ? [...sharedOptions(after)]
          : after.form == HskForm.choice
              ? ['', '', '', '']
              : null,
    )..paperLevel = after.paperLevel;
    _renumbering(() {
      if (draft.slots.any((s) => s.number == number)) {
        for (final s in draft.slots) {
          if (s.number >= number) s.number++;
        }
      }
      draft.slots.insert(draft.slots.indexOf(after) + 1, slot);
    }, alsoEdited: slot);
    return slot;
  }

  /// Owner 2026-12-02: a new question on [pageNumber], after the last one
  /// shown there (or the last one of the pages before; question 1 when
  /// there is none).
  HskSlot addSlotOnPage(int pageNumber) {
    final shown = visible;
    HskSlot? after = shown.isNotEmpty ? shown.last : null;
    if (after == null) {
      for (final s in draft.slots) {
        if (s.page >= 1 && s.page <= pageNumber) after = s;
      }
    }
    if (after == null) {
      final slot = HskSlot(number: 1, skill: 'reading', section: '', page: pageNumber);
      _renumbering(() {
        if (draft.slots.any((s) => s.number == 1)) {
          for (final s in draft.slots) {
            s.number++;
          }
        }
        draft.slots.insert(0, slot);
      }, alsoEdited: slot);
      return slot;
    }
    final slot = addSlotAfter(after);
    slot
      ..page = pageNumber
      ..picturePage = pageNumber;
    notifyListeners();
    return slot;
  }

  /// Owner 2026-12-02: a question the reader made up (or read twice).
  void removeSlot(HskSlot slot, {bool renumber = false}) {
    _renumbering(() {
      draft.slots.removeWhere((s) => identical(s, slot));
      if (renumber) {
        for (final s in draft.slots) {
          if (s.number > slot.number) s.number--;
        }
      }
    });
  }

  /// False when [number] belongs to another question.
  bool setNumber(HskSlot slot, int number) {
    if (number < 1) return false;
    if (draft.slots.any((s) => !identical(s, slot) && s.number == number)) return false;
    _renumbering(() => slot.number = number, alsoEdited: slot);
    return true;
  }

  Future<List<QuestionBankItem>> buildItems({
    required AppUser? user,
    required String ownerId,
    required Future<String> Function(Uint8List png, String name) upload,
    required String Function(int done, int total) pictureLabel,
  }) async {
    saving = true;
    notifyListeners();
    try {
      return await HskPaperImport.toBankItems(
        draft,
        pages,
        user: user,
        pdfBytes: pdfBytes,
        ownerId: ownerId,
        fileName: fileName,
        upload: upload,
        onPicture: (done, total) {
          savingDetail = pictureLabel(done, total);
          notifyListeners();
        },
      );
    } finally {
      saving = false;
      savingDetail = '';
      notifyListeners();
    }
  }
}

/// Result of the proofreading screen: the items to add, and how the
/// proofreading went (for the report).
class HskProofreadResult {
  const HskProofreadResult({
    required this.items,
    required this.untouched,
    required this.total,
    required this.duration,
  });

  final List<QuestionBankItem> items;

  /// Questions the admin did not change.
  final int untouched;
  final int total;
  final Duration duration;
}
