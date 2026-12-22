import '../../core/constants/app_constants.dart';
import '../../core/utils/answer_key_parser.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/exercise.dart';
import '../../models/exercise_category.dart';
import '../../models/exercise_skill_category.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';

/// Review 2026-12-10: what the question bank editor holds, as plain values
/// (no widgets, no Firebase), so loading a question, building the saved
/// question, the checks and the "unsaved changes" signature can be tested.
///
/// The text fields keep the raw text of the editor's boxes (untrimmed); the
/// editor copies its controllers in before it asks anything.
class QuestionBankDraft {
  QuestionBankDraft({
    this.type = ExerciseType.multipleChoice,
    this.skill = ExerciseSkillCategory.reading,
    this.category = ExerciseCategory.exercise,
    String? level,
    this.correctIndex = 0,
    this.imageUrl = '',
    this.audioUrl = '',
    this.prompt = '',
    this.tags = '',
    this.keyword = '',
    this.blank = '',
    this.explanation = '',
    this.source = '',
    this.sourceMinutes = '',
    this.lines = '',
    this.otherOrders = '',
    List<String>? options,
    List<String>? optionImageUrls,
  })  : level = level ?? AppConstants.hskLevels.first,
        options = options ?? [],
        optionImageUrls = optionImageUrls ?? [];

  /// Loads a saved question into the editor's values.
  factory QuestionBankDraft.fromItem(QuestionBankItem e) {
    final q = e.question;
    final d = QuestionBankDraft(
      type: e.type,
      skill: e.skillCategory ?? ExerciseSkillCategory.forExerciseType(e.type),
      level: e.level,
      category: e.category,
      tags: e.tags.join(', '),
      prompt: q.prompt,
      correctIndex: q.correctIndex,
      imageUrl: q.imageUrl,
      audioUrl: q.audioUrl,
      keyword: q.keyword,
      blank: q.blankNumber?.toString() ?? '',
      explanation: q.explanation,
    );
    switch (e.type) {
      case ExerciseType.composeSentences:
        d.lines = q.segments.join('\n');
        d.otherOrders = q.altOrders.join('\n');
      case ExerciseType.matching:
      case ExerciseType.readingCloze:
      case ExerciseType.typeHanzi:
      case ExerciseType.typePinyin:
      case ExerciseType.fillBlanks:
        d.lines = q.options.join('\n');
      case ExerciseType.essay:
        d.keyword = q.keywords.join(', ');
        d.source = q.sourceText;
        d.sourceMinutes = q.sourceSeconds > 0 ? '${q.sourceSeconds ~/ 60}' : '';
      case ExerciseType.multipleChoice:
      case ExerciseType.listening:
        final images = q.optionImageUrls;
        for (final (i, o) in q.options.indexed) {
          d.options.add(o);
          d.optionImageUrls.add(i < images.length ? images[i] : '');
        }
      case ExerciseType.pictureSentence:
        break;
    }
    return d;
  }

  /// A new question for [sheet]: type, level, skill, category and tags start
  /// from the sheet; matching and fill in the blank copy its word bank.
  factory QuestionBankDraft.forSheet(QuestionBankSheet sheet) {
    final first = sheet.first;
    final d = QuestionBankDraft(
      type: first.type,
      skill: first.skillCategory ??
          ExerciseSkillCategory.forExerciseType(first.type),
      level: first.level,
      category: first.category,
      tags: sheet.tags.join(', '),
    );
    // Matching and fill in the blank share one word bank per sheet.
    if (d.usesWordBank) d.lines = first.question.options.join('\n');
    return d;
  }

  ExerciseType type;
  ExerciseSkillCategory skill;
  ExerciseCategory category;
  String level;
  int correctIndex;
  String imageUrl;
  String audioUrl;

  String prompt;

  /// Comma-separated, as typed.
  String tags;

  /// Pinyin hint (type the hanzi), required word (picture sentence) or the
  /// essay keywords.
  String keyword;

  /// Blank number of a reading cloze, as typed.
  String blank;
  String explanation;

  /// Free writing (essay): a text shown for a set time, then hidden (HSK 6).
  String source;
  String sourceMinutes;

  /// One entry per line: word bank (matching, fill in the blank), accepted
  /// answers (type the hanzi, pinyin, blanks) or sentence parts (compose).
  String lines;

  /// Word order: other fully right sentences, one per line.
  String otherOrders;

  /// Multiple choice / listening: the text of each choice.
  List<String> options;

  /// Picture of each choice (HSK listening part 1), '' when the choice is
  /// text only. Kept the same length as [options].
  final List<String> optionImageUrls;

  bool get usesWordBank =>
      type == ExerciseType.matching || type == ExerciseType.readingCloze;

  /// Changing the type resets the skill to the type's own.
  void changeType(ExerciseType t) {
    type = t;
    skill = ExerciseSkillCategory.forExerciseType(t);
  }

  /// Choice questions start with four empty choices, never fewer than two.
  static int minChoices(int count) => count == 0 ? 4 : 2;

  /// Pads [options] (and [optionImageUrls]) to [minChoices].
  void ensureChoices() {
    final target = minChoices(options.length);
    while (options.length < target) {
      options.add('');
    }
    while (optionImageUrls.length < options.length) {
      optionImageUrls.add('');
    }
  }

  /// The non-empty lines of [text], trimmed.
  static List<String> splitLines(String text) => text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  List<String> get lineList => splitLines(lines);

  /// [otherOrders] without repeats of each other or of [lines] in order.
  List<String> get otherOrderList {
    final seen = {AnswerKeyParser.bareSentence(lineList.join())};
    return [
      for (final s in splitLines(otherOrders))
        if (seen.add(AnswerKeyParser.bareSentence(s))) s,
    ];
  }

  List<String> get tagList => tags
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  /// The question as it is saved.
  ExerciseQuestion toQuestion() {
    final p = prompt.trim();
    final kw = keyword.trim();
    final expl = explanation.trim();
    switch (type) {
      case ExerciseType.composeSentences:
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          segments: lineList,
          altOrders: otherOrderList,
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
      case ExerciseType.matching:
      case ExerciseType.readingCloze:
        final bank = lineList;
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          options: bank,
          correctIndex:
              bank.isEmpty ? 0 : correctIndex.clamp(0, bank.length - 1),
          blankNumber: type == ExerciseType.readingCloze
              ? int.tryParse(blank.trim())
              : null,
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
      case ExerciseType.typeHanzi:
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          keyword: kw,
          options: lineList,
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
      case ExerciseType.pictureSentence:
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          keyword: kw,
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
      case ExerciseType.typePinyin:
      case ExerciseType.fillBlanks:
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          options: lineList,
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
      case ExerciseType.essay:
        final minutes = int.tryParse(sourceMinutes.trim()) ?? 0;
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          keywords: kw
              .split(RegExp(r'[,，、;；/\s]+'))
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList(),
          sourceText: source.trim(),
          sourceSeconds: minutes > 0 ? minutes * 60 : 0,
          imageUrl: imageUrl,
        );
      case ExerciseType.multipleChoice:
      case ExerciseType.listening:
        final texts = <String>[];
        final images = <String>[];
        for (final (i, o) in options.indexed) {
          final text = o.trim();
          final image = i < optionImageUrls.length ? optionImageUrls[i] : '';
          // A picture choice may have no text: it is the letter.
          if (text.isEmpty && image.isEmpty) continue;
          texts.add(text.isEmpty ? String.fromCharCode(65 + texts.length) : text);
          images.add(image);
        }
        return ExerciseQuestion(
          prompt: p,
          explanation: expl,
          options: texts,
          optionImageUrls: images.every((u) => u.isEmpty) ? const [] : images,
          correctIndex:
              texts.isEmpty ? 0 : correctIndex.clamp(0, texts.length - 1),
          imageUrl: imageUrl,
          audioUrl: audioUrl,
        );
    }
  }

  /// Null when the question is complete, else what is missing. [q] is
  /// [toQuestion] when not given.
  String? validate(AppLocalizations l, [ExerciseQuestion? q]) {
    q ??= toQuestion();
    switch (type) {
      case ExerciseType.composeSentences:
        if (q.segments.length < 2) return l.bankEditorNeedTwoParts;
        for (final s in q.altOrders) {
          if (AnswerKeyParser.orderSegments(q.segments, s) == null) {
            return l.bankEditorOtherOrderWrong(s);
          }
        }
      case ExerciseType.matching:
      case ExerciseType.readingCloze:
        if (q.prompt.isEmpty) return l.bankEditorEnterQuestion;
        if (q.options.length < 2) return l.bankEditorNeedTwoWords;
      case ExerciseType.typeHanzi:
        if (q.keyword.isEmpty) return l.bankEditorEnterPinyin;
        if (q.acceptedAnswers.isEmpty) return l.bankEditorNeedAccepted;
      case ExerciseType.pictureSentence:
        if (q.keyword.isEmpty) return l.bankEditorEnterKeyword;
      case ExerciseType.typePinyin:
        if (q.prompt.isEmpty) return l.bankEditorEnterQuestion;
        if (q.acceptedAnswers.isEmpty) return l.bankEditorNeedAccepted;
      case ExerciseType.essay:
        if (q.prompt.isEmpty) return l.bankEditorEnterQuestion;
      case ExerciseType.fillBlanks:
        final blanks = ExerciseType.blankMark.allMatches(q.prompt).length;
        if (blanks == 0) return l.bankEditorNeedBlanks;
        if (q.options.isNotEmpty && q.options.length != blanks) {
          return l.bankEditorBlankCountMismatch(blanks);
        }
      case ExerciseType.multipleChoice:
      case ExerciseType.listening:
        if (q.prompt.isEmpty) return l.bankEditorEnterQuestion;
        if (q.options.length < 2) return l.bankEditorNeedTwoChoices;
        // The marked answer may sit past the last choice after a type
        // change (a 6-word bank answered F, then 4 choices): not a crash.
        if (correctIndex >= options.length ||
            (options[correctIndex].trim().isEmpty &&
                (correctIndex >= optionImageUrls.length ||
                    optionImageUrls[correctIndex].isEmpty))) {
          return l.bankEditorCorrectEmpty;
        }
    }
    return null;
  }

  /// Where a new question goes on [sheet]: after the last one. Null for a
  /// stand-alone question.
  static int? nextSheetIndex(QuestionBankSheet? sheet) => sheet == null
      ? null
      : sheet.items
              .map((i) => i.sheetIndex ?? -1)
              .fold(-1, (a, b) => a > b ? a : b) +
          1;

  /// [existing] was saved without its answer and [q] still holds what was
  /// stored: the printed word order, or the first choice.
  static bool answerUntouched(
      QuestionBankItem existing, ExerciseType type, ExerciseQuestion q) {
    if (!existing.keyMissing) return false;
    final old = existing.question;
    if (type == ExerciseType.composeSentences) {
      return existing.type == type && _sameList(old.segments, q.segments);
    }
    return _hasChoices(type) &&
        _hasChoices(existing.type) &&
        old.correctIndex == q.correctIndex;
  }

  static bool _hasChoices(ExerciseType t) => switch (t) {
        ExerciseType.multipleChoice ||
        ExerciseType.listening ||
        ExerciseType.matching ||
        ExerciseType.readingCloze =>
          true,
        _ => false,
      };

  /// The bank item that is written: [existing] keeps its id, sheet and usage;
  /// a new question on [sheet] goes last on it. [keyMissing]: its answer is
  /// still not set.
  QuestionBankItem toItem({
    required String ownerId,
    QuestionBankItem? existing,
    QuestionBankSheet? sheet,
    ExerciseQuestion? question,
    bool keyMissing = false,
  }) {
    return QuestionBankItem(
      id: existing?.id ?? '',
      ownerId: ownerId,
      type: type,
      question: question ?? toQuestion(),
      skillCategory: skill,
      level: level,
      category: category,
      tags: tagList,
      sheetCode: existing?.sheetCode ?? sheet?.key,
      sheetTitle: existing?.sheetTitle ?? sheet?.title,
      sheetIndex: existing?.sheetIndex ?? nextSheetIndex(sheet),
      usageCount: existing?.usageCount ?? 0,
      lastUsedAt: existing?.lastUsedAt,
      sourceExerciseId: existing?.sourceExerciseId,
      keyMissing: keyMissing,
    );
  }

  /// The word bank is one list per worksheet: the other questions of [sheet]
  /// that still hold an older version of [question]'s bank. Empty when this
  /// type has no word bank or there is no sheet.
  List<String> staleWordBankIds({
    required QuestionBankSheet? sheet,
    required String? existingId,
    required ExerciseQuestion question,
  }) {
    if (!usesWordBank || sheet == null) return const [];
    return [
      for (final s in sheet.items)
        if (s.id != existingId && !_sameList(s.question.options, question.options))
          s.id,
    ];
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Everything the editor holds, for the "Discard your changes?" check.
  String signature() => [
        type.name,
        skill.name,
        category.name,
        level,
        '$correctIndex',
        imageUrl,
        audioUrl,
        prompt,
        tags,
        keyword,
        blank,
        explanation,
        source,
        sourceMinutes,
        lines,
        otherOrders,
        ...options,
        ...optionImageUrls,
      ].join('|');
}
