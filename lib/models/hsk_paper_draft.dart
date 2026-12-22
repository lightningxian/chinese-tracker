import '../core/constants/hsk_characters.dart';
import '../services/hsk_paper/paper_image_ops.dart';
import 'ai_worksheet.dart';
import 'exercise_type.dart';

/// Forms of a question on an HSK paper; the same names the AI reader uses
/// ([AiQuestion.type]), so a draft saves through the same path.
abstract final class HskForm {
  static const picture = 'picture_choice';
  static const trueFalse = 'true_false';
  static const choice = 'choice';
  static const matching = 'matching';
  static const wordBank = 'cloze';
  static const reorder = 'reorder';
  static const pinyinChar = 'write_hanzi';
  static const sentenceWithWord = 'sentence_with_word';

  /// Standard Course (owner 2026-11-25): many right answers (make words,
  /// fill in from the textbook text); a teacher marks it.
  static const open = 'open_answer';

  /// Standard Course review (owner 2026-11-25): blanks with one typed
  /// answer each ([HskSlot.accepted], in order).
  static const fillBlanks = 'fill_blanks';

  /// Standard Course block kind only (never a slot's form): two blanks and
  /// two characters to place; saved as a [choice] of the two orders.
  static const charPair = 'char_pair';

  static const all = [
    picture,
    trueFalse,
    choice,
    matching,
    wordBank,
    reorder,
    pinyinChar,
    sentenceWithWord,
    open,
    fillBlanks,
  ];
}

/// One question slot of a paper being proofread. Every number the format
/// expects has a slot, also when the reader found nothing for it.
class HskSlot {
  HskSlot({
    required this.number,
    required this.skill,
    this.section = '',
    this.form = HskForm.choice,
    this.page = 0,
    this.prompt = '',
    List<String>? options,
    List<String>? segments,
    this.keyword = '',
    List<String>? accepted,
    List<PixelBox>? pictures,
    this.picturePage = 0,
    this.missing = false,
    this.unsure = false,
    this.optionsIncomplete = false,
    this.correctIndex,
  })  : options = options ?? [],
        segments = segments ?? [],
        accepted = accepted ?? [],
        pictures = pictures ?? [];

  /// Owner 2026-12-02: questions can be added, removed and renumbered
  /// while proofreading.
  int number;

  /// `listening`, `reading` or `writing`.
  String skill;

  /// Printed heading, e.g. `一、听力 · 第一部分 · 第1-5题`.
  String section;
  String form;

  /// 1-based page the question was read from (0 = not found).
  int page;
  String prompt;
  List<String> options;
  List<String> segments;

  /// Pinyin of a character gap, or the word to use in a sentence.
  String keyword;
  List<String> accepted;

  /// Picture choices (A, B, C…) on [picturePage], in pixels of that page;
  /// for a question that is not a picture choice (a true/false picture, a
  /// picture to write about), its own picture.
  List<PixelBox> pictures;
  int picturePage;

  /// While reading (not saved): the pictures its level's format gives it
  /// (n per question, -1 the block's shared pictures), the last page of
  /// its block, and whether the format decided its form.
  int wantPictures = 0;
  int examplePictures = 0;

  /// While reading: the block's pictures did not add up (one was not
  /// found, or two were read as one); check them.
  bool picturesUnsure = false;
  int picturePageEnd = 0;
  bool fromTemplate = false;

  /// The reader found no line for this number: type it.
  bool missing;

  /// The printed number was misread; the slot was placed by its order.
  bool unsure;

  /// A shared list had a letter the reader could not read.
  bool optionsIncomplete;

  /// The admin pressed "Looks right": a [doubt] no longer flags the slot.
  bool checked = false;

  /// Owner 2026-11-24: the right answer, marked while proofreading (the
  /// index of a choice, a letter of a shared list or picture, 0 = true and
  /// 1 = false); null until the admin marks it.
  int? correctIndex;

  /// Owner 2026-11-24: word order: the admin put the words in the right
  /// order ([segments] now holds that order, which is the answer).
  bool orderSet = false;

  /// Whether the right answer is set, for the forms that have one (free
  /// writing is marked by a teacher and has none).
  bool get answered => switch (form) {
        HskForm.reorder => orderSet,
        HskForm.pinyinChar => accepted.any((a) => a.trim().isNotEmpty),
        HskForm.fillBlanks => blankCount > 0 &&
            accepted.where((a) => a.trim().isNotEmpty).length == blankCount,
        HskForm.sentenceWithWord || HskForm.open => true,
        _ => correctIndex != null,
      };

  /// Forms that have one right choice to mark.
  bool get hasChoiceAnswer =>
      form == HskForm.choice ||
      form == HskForm.matching ||
      form == HskForm.wordBank ||
      form == HskForm.picture ||
      form == HskForm.trueFalse;

  /// Blanks in [prompt] for [HskForm.fillBlanks], counted the way the
  /// player draws its boxes ([ExerciseType.blankMark]).
  int get blankCount => ExerciseType.blankMark.allMatches(prompt).length;

  static final _cjk = RegExp(r'[㐀-鿿]');
  static final _toneMark = RegExp(r'[āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜ]');

  /// What looks wrong in what the reader made of this slot, measured on
  /// H326202Z (docs/PLAN.md §6): [doubtOptions] a text choice with no
  /// Chinese character (`H#EXLT`), [doubtTones] pinyin with no tone mark
  /// (the engine drops them), [doubtSplit] words to order that came out
  /// mostly as single characters. Null when nothing does.
  String? get doubt {
    if ((form == HskForm.choice ||
            form == HskForm.matching ||
            form == HskForm.wordBank) &&
        options.any((o) => o.trim().isNotEmpty && !_cjk.hasMatch(o))) {
      return doubtOptions;
    }
    if (form == HskForm.pinyinChar &&
        keyword.trim().isNotEmpty &&
        !_toneMark.hasMatch(keyword)) {
      return doubtTones;
    }
    if (form == HskForm.reorder && segments.length >= 4) {
      final singles = segments.where((s) => s.runes.length == 1).length;
      if (singles / segments.length >= 0.6) return doubtSplit;
    }
    // Build 1C (docs/PLAN.md §4, Must 4 and the PaddleOCR measure): the
    // new reader rarely garbles a line, but a single wrong character, a
    // stray mark or a lost gap still slips through.
    if (form == HskForm.pinyinChar && !prompt.contains(_gap)) return doubtGap;
    if (oddForm) return doubtForm;
    bool endsInComma(String s) => s.trim().endsWith('，') || s.trim().endsWith(',');
    if (_strayMark.hasMatch(_allText) ||
        endsInComma(prompt) ||
        options.any(endsInComma)) {
      return doubtMarks;
    }
    if (unknownCharacters.isNotEmpty) return doubtLevel;
    return null;
  }

  static const doubtOptions = 'options';
  static const doubtTones = 'tones';
  static const doubtSplit = 'split';
  static const doubtGap = 'gap';
  static const doubtForm = 'form';
  static const doubtMarks = 'marks';
  static const doubtLevel = 'level';

  /// HSK level of the paper (for [unknownCharacters]); null = not checked.
  int? paperLevel;

  /// The other questions of its block have another form (one word-bank
  /// sentence read without its gap becomes a matching one).
  bool oddForm = false;

  static final _gap = RegExp(r'[（(]\s*[)）]');
  // Doubled punctuation, a dash between two characters, a sentence that
  // ends in a comma, a bracket with something odd inside.
  static final _strayMark = RegExp(
      r'[，。、？！,.?!]{2,}|(?<=[㐀-鿿])\s*[-–_~]\s*(?=[㐀-鿿])|[（(]\s*[，。,.、]\s*[)）]');

  String get _allText => [prompt, ...options, ...segments].join('\n');

  /// Characters above the paper's level (HSK 1-3 lists): a look-alike the
  /// reader picked, a traditional form, or a name or place.
  List<String> get unknownCharacters => paperLevel == null
      ? const []
      : HskCharacters.outside([prompt, ...options, ...segments].join(), paperLevel!);

  /// Needs the admin's eye before saving.
  bool get flagged =>
      missing ||
      unsure ||
      optionsIncomplete ||
      (!checked && doubt != null) ||
      (form == HskForm.picture && pictures.length < 2) ||
      (wantPictures > 0 && pictures.length < wantPictures) ||
      picturesUnsure ||
      (form == HskForm.reorder && segments.length < 2) ||
      (form == HskForm.pinyinChar && keyword.trim().isEmpty) ||
      (form == HskForm.open && prompt.trim().isEmpty) ||
      (form == HskForm.fillBlanks && blankCount == 0) ||
      ((form == HskForm.choice ||
              form == HskForm.matching ||
              form == HskForm.wordBank) &&
          options.where((o) => o.trim().isNotEmpty).length < 2);
}

/// What the built-in reader made of one paper.
class HskPaperDraft {
  HskPaperDraft({
    this.code = '',
    this.level,
    this.title = '',
    required this.slots,
    Map<String, int>? expected,
    this.standardCourse = false,
    this.context = '',
  }) : expected = expected ?? {};

  String code;
  int? level;
  String title;

  /// Owner 2026-11-25: a Standard Course lesson (saved as a Standard
  /// Course worksheet, not an HSK simulation).
  bool standardCourse;

  /// Standard Course: the textbook dialogues and new words, shown to the
  /// students while they answer (edited on the proofreading screen).
  String context;
  final List<HskSlot> slots;

  /// Questions per skill the format expects (`listening` → 40).
  final Map<String, int> expected;

  int countFor(String skill) => slots.where((s) => s.skill == skill).length;

  List<int> get missingNumbers =>
      [for (final s in slots) if (s.missing) s.number];

  List<HskSlot> get flagged => [for (final s in slots) if (s.flagged) s];

  /// Marks the questions whose form differs from most of their block
  /// ([HskSlot.oddForm]); run again once the picture questions are known.
  void markOddForms() {
    final blocks = <String, List<HskSlot>>{};
    for (final s in slots) {
      s.oddForm = false;
      if (!s.missing && s.section.isNotEmpty) {
        (blocks[s.section] ??= []).add(s);
      }
    }
    for (final block in blocks.values) {
      if (block.length < 3) continue;
      final forms = <String, int>{};
      for (final s in block) {
        forms[s.form] = (forms[s.form] ?? 0) + 1;
      }
      final top = (forms.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .first;
      if (top.value * 2 <= block.length) continue;
      for (final s in block) {
        if (s.form != top.key) s.oddForm = true;
      }
    }
  }

  /// The draft in the AI reader's shape, so saving reuses
  /// `QuestionBankAiImportUtils` (one worksheet, pictures cut from the
  /// pages). [pageSizes] maps a page to its pixel size (boxes become
  /// thousandths of the page).
  AiWorksheet toAiWorksheet(Map<int, (int width, int height)> pageSizes) {
    AiBox? box(int page, PixelBox b) {
      final size = pageSizes[page];
      if (size == null) return null;
      final (w, h) = size;
      int t(int v, int of) => (v * 1000 / of).round().clamp(0, 1000);
      final out = AiBox(
        page: page,
        ymin: t(b.y0, h),
        xmin: t(b.x0, w),
        ymax: t(b.y1, h),
        xmax: t(b.x1, w),
      );
      return out.isValid ? out : null;
    }

    final sections = <AiSection>[];
    for (final slot in slots) {
      final boxes = [
        for (final b in slot.pictures)
          if (box(slot.picturePage, b) case final x?) x,
      ];
      final question = AiQuestion(
        number: slot.number,
        type: slot.form,
        page: slot.page < 1 ? 1 : slot.page,
        prompt: slot.prompt.trim(),
        options: [for (final o in slot.options) o.trim()],
        correctIndex: slot.correctIndex,
        segments: [
          for (final s in slot.segments)
            if (s.trim().isNotEmpty) s.trim(),
        ],
        orderKnown: slot.orderSet,
        keyword: slot.keyword.trim(),
        accepted: [
          for (final a in slot.accepted)
            if (a.trim().isNotEmpty) a.trim(),
        ],
        optionImageBoxes: slot.form == HskForm.picture ? boxes : const [],
        // Owner 2026-12-02: the picture of a true/false or writing question.
        imageBox: slot.form != HskForm.picture && boxes.isNotEmpty ? boxes.first : null,
      );
      final last = sections.isEmpty ? null : sections.last;
      if (last != null &&
          last.title == slot.section &&
          last.skill == slot.skill) {
        sections[sections.length - 1] = AiSection(
          title: last.title,
          skill: last.skill,
          questions: [...last.questions, question],
        );
      } else {
        sections.add(AiSection(
          title: slot.section,
          skill: slot.skill,
          questions: [question],
        ));
      }
    }
    return AiWorksheet(
      title: title,
      code: code,
      hskLevel: level,
      category: standardCourse ? 'hsk_standard_course' : 'hsk_simulation',
      sections: sections,
      context: standardCourse ? context.trim() : '',
    );
  }
}
