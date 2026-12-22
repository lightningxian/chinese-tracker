import 'package:cloud_firestore/cloud_firestore.dart';

import 'exercise.dart';
import 'exercise_category.dart';
import 'exercise_skill_category.dart';
import 'exercise_type.dart';
import 'paper_proof_record.dart';

/// A reusable question in the shared question bank. Wraps an
/// [ExerciseQuestion] (using the same serialization) so a bank question drops
/// straight into an exercise/quiz. Ownership mirrors lessons/exercises via
/// [ownerId] (`AppConstants.contentTeacherId`).
///
/// Questions scanned from one of the centre's worksheets remember the sheet
/// ([sheetCode], [sheetTitle], [sheetIndex]) so the bank can show the sheet as
/// one entry and the exercise form can add it whole.
class QuestionBankItem {
  const QuestionBankItem({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.question,
    this.skillCategory,
    this.level,
    this.category = ExerciseCategory.exercise,
    this.tags = const [],
    this.sheetCode,
    this.sheetTitle,
    this.sheetIndex,
    this.section,
    this.sectionAudioUrl,
    this.transcript,
    this.context,
    this.paperRecord,
    this.answerSheet,
    this.keyMissing = false,
    this.paperNumber,
    this.usageCount = 0,
    this.lastUsedAt,
    this.updatedAt,
    this.sourceExerciseId,
    this.createdBy,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final ExerciseType type;
  final ExerciseQuestion question;
  final ExerciseSkillCategory? skillCategory;
  final String? level;

  /// Exercise, quiz, exam or HSK simulation: the same on every question of
  /// a worksheet.
  final ExerciseCategory category;
  final List<String> tags;

  /// Worksheet code printed on the sheet, e.g. `310001-RDG`.
  final String? sheetCode;

  /// Title printed on the sheet, e.g. `Soal Latihan HSK 3 A`.
  final String? sheetTitle;

  /// Position of the question on the sheet (0-based), keeps the sheet order.
  final int? sheetIndex;

  /// Heading of the part of the paper this question belongs to, e.g.
  /// `一、听力 · 第一部分 · 第1-5题` on an HSK paper. The player shows it
  /// above the first question of each part. Null for plain worksheets.
  final String? section;

  /// Audio of the listening part (one recording for the whole part, as the
  /// real HSK plays it). Stored on every listening question of the sheet;
  /// the player shows one player while those questions are open.
  final String? sectionAudioUrl;

  /// What the recording says (Build 1B), typed, pasted or read from the
  /// official listening script. Kept on every question of the sheet; set
  /// with `FirestoreService.setQuestionBankTranscript`, never by [toMap].
  /// Students only receive it from `getTestReview` after the session.
  final String? transcript;

  /// Standard Course (owner 2026-11-25): the textbook dialogues and new
  /// words the questions are about. Kept on every question of the sheet;
  /// the player shows it while those questions are open (it is no key).
  final String? context;

  /// How the scanned paper was read and proofread (Build 1C), on every
  /// question of a worksheet made with **Scan paper**.
  final PaperProofRecord? paperRecord;

  /// The answer-sheet PDF the key was read from (owner 2026-11-26), on
  /// every question of the sheet; set with
  /// `FirestoreService.setQuestionBankAnswerSheet`, never by [toMap].
  final AnswerSheetFile? answerSheet;

  /// Owner 2026-12-21: saved from a scan with no answer for this choice
  /// question (it reads as the first choice until someone sets it), or a
  /// word order whose right order nobody set (2026-12-22). Cleared by the Answer key dialog, the answer sheet and the question editor.
  final bool keyMissing;

  /// The number printed on the paper (owner 2026-12-21), saved by Scan
  /// paper. Answer keys and answer sheets match by it, so a question left
  /// out of the worksheet never moves the answers after it. Null on
  /// worksheets saved before: they match by position.
  final int? paperNumber;

  /// Whether the question still needs its answer before students sit it:
  /// [keyMissing], or a typed answer, word order or blank left empty. Free
  /// writing is marked by a teacher and never needs one.
  bool get needsAnswer {
    final q = question;
    switch (type) {
      case ExerciseType.essay || ExerciseType.pictureSentence:
        return false;
      case ExerciseType.composeSentences:
        return keyMissing || q.segments.length < 2;
      case ExerciseType.typeHanzi ||
            ExerciseType.typePinyin ||
            ExerciseType.fillBlanks:
        return keyMissing || q.options.every((o) => o.trim().isEmpty);
      default:
        final count = q.options.length > q.optionImageUrls.length
            ? q.options.length
            : q.optionImageUrls.length;
        return keyMissing || q.correctIndex < 0 || q.correctIndex >= count;
    }
  }

  /// A listening question: its skill, its type, or a 听 part heading.
  bool get isListening =>
      skillCategory == ExerciseSkillCategory.listening ||
      type == ExerciseType.listening ||
      (section ?? '').contains('听');

  final int usageCount;
  final DateTime? lastUsedAt;
  final DateTime? updatedAt;
  final String? sourceExerciseId;
  final String? createdBy;
  final DateTime? createdAt;

  /// The centre's sheet codes: six or seven digits, a dash and the form
  /// letters (`310001-RDG`, `300001-KLM`).
  static final sheetCodePattern = RegExp(r'^\d{6,7}-(RDG|KLM|WRT|CRT|KK)$');

  /// The worksheet this question belongs to, or null for a question typed or
  /// pasted on its own. Questions imported before [sheetCode] existed carry
  /// the code as their first tag, so that counts too.
  String? get sheetKey {
    if (sheetCode != null && sheetCode!.isNotEmpty) return sheetCode;
    for (final tag in tags) {
      if (sheetCodePattern.hasMatch(tag)) return tag;
    }
    return null;
  }

  String get prompt => question.prompt;

  /// What identifies the question when shown in a list: the prompt, or for a
  /// compose item its sentence, or the keyword of a picture / hanzi item.
  String get displayText {
    if (prompt.trim().isNotEmpty) return prompt;
    if (question.segments.isNotEmpty) return question.segments.join(' / ');
    if (question.keyword.isNotEmpty) return question.keyword;
    return '';
  }

  /// Dedupe key: same content + type = already in bank. Built from
  /// [displayText], so compose items (which have no prompt) stay distinct.
  String get dedupeKey => '${type.value}::${displayText.trim().toLowerCase()}';

  factory QuestionBankItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final type = ExerciseType.fromValue(data['type'] as String?);
    return QuestionBankItem(
      id: doc.id,
      ownerId: data['ownerId'] as String? ?? '',
      type: type,
      question: ExerciseQuestion.fromMap(
        Map<String, dynamic>.from(data['question'] as Map? ?? data),
        exerciseType: type,
      ),
      skillCategory: data['skillCategory'] == null
          ? null
          : ExerciseSkillCategory.fromValue(data['skillCategory'] as String?),
      level: data['level'] as String?,
      category: ExerciseCategory.fromValue(data['category'] as String?),
      tags: List<String>.from(data['tags'] as List? ?? const []),
      sheetCode: data['sheetCode'] as String?,
      sheetTitle: data['sheetTitle'] as String?,
      sheetIndex: (data['sheetIndex'] as num?)?.toInt(),
      section: data['section'] as String?,
      sectionAudioUrl: data['sectionAudioUrl'] as String?,
      transcript: data['transcript'] as String?,
      context: data['context'] as String?,
      paperRecord: data['paperRecord'] is Map
          ? PaperProofRecord.fromMap(
              Map<String, dynamic>.from(data['paperRecord'] as Map))
          : null,
      answerSheet: AnswerSheetFile.fromMap(data['answerSheet']),
      keyMissing: data['keyMissing'] == true,
      paperNumber: (data['paperNumber'] as num?)?.toInt(),
      usageCount: data['usageCount'] as int? ?? 0,
      lastUsedAt: (data['lastUsedAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      sourceExerciseId: data['sourceExerciseId'] as String?,
      createdBy: data['createdBy'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'ownerId': ownerId,
        'type': type.value,
        'prompt': question.prompt,
        'question': question.toMap(type),
        if (skillCategory != null) 'skillCategory': skillCategory!.value,
        if (level != null && level!.isNotEmpty) 'level': level,
        'category': category.value,
        'tags': tags,
        if (sheetCode != null && sheetCode!.isNotEmpty) 'sheetCode': sheetCode,
        if (sheetTitle != null && sheetTitle!.isNotEmpty)
          'sheetTitle': sheetTitle,
        if (sheetIndex != null) 'sheetIndex': sheetIndex,
        if (section != null && section!.isNotEmpty) 'section': section,
        if (sectionAudioUrl != null && sectionAudioUrl!.isNotEmpty)
          'sectionAudioUrl': sectionAudioUrl,
        if (context != null && context!.trim().isNotEmpty) 'context': context,
        if (paperRecord != null) 'paperRecord': paperRecord!.toMap(),
        if (keyMissing) 'keyMissing': true,
        if (paperNumber != null) 'paperNumber': paperNumber,
        'usageCount': usageCount,
        if (sourceExerciseId != null && sourceExerciseId!.isNotEmpty)
          'sourceExerciseId': sourceExerciseId,
      };

  QuestionBankItem copyWith({
    String? id,
    String? ownerId,
    ExerciseType? type,
    ExerciseQuestion? question,
    ExerciseSkillCategory? skillCategory,
    String? level,
    ExerciseCategory? category,
    List<String>? tags,
    String? sheetCode,
    String? sheetTitle,
    int? sheetIndex,
    String? section,
    String? sectionAudioUrl,
    PaperProofRecord? paperRecord,
    int? usageCount,
    bool? keyMissing,
    int? paperNumber,
    DateTime? lastUsedAt,
    DateTime? updatedAt,
    String? sourceExerciseId,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return QuestionBankItem(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      type: type ?? this.type,
      question: question ?? this.question,
      skillCategory: skillCategory ?? this.skillCategory,
      level: level ?? this.level,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      sheetCode: sheetCode ?? this.sheetCode,
      sheetTitle: sheetTitle ?? this.sheetTitle,
      sheetIndex: sheetIndex ?? this.sheetIndex,
      section: section ?? this.section,
      sectionAudioUrl: sectionAudioUrl ?? this.sectionAudioUrl,
      transcript: transcript,
      context: context,
      paperRecord: paperRecord ?? this.paperRecord,
      answerSheet: answerSheet,
      keyMissing: keyMissing ?? this.keyMissing,
      paperNumber: paperNumber ?? this.paperNumber,
      usageCount: usageCount ?? this.usageCount,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      sourceExerciseId: sourceExerciseId ?? this.sourceExerciseId,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// The questions of one worksheet (or one question on its own), as the bank
/// lists them. Built by [QuestionBankSheet.group] from a flat bank.
class QuestionBankSheet {
  const QuestionBankSheet({required this.key, required this.items});

  /// [QuestionBankItem.sheetKey], or null for a stand-alone question.
  final String? key;

  /// In sheet order.
  final List<QuestionBankItem> items;

  bool get isSheet => key != null;
  QuestionBankItem get first => items.first;
  int get count => items.length;
  int get usageCount => items.fold(0, (total, item) => total + item.usageCount);

  /// Sheet code, or the single question's text.
  String get code => key ?? first.displayText;

  /// What the row shows: the printed title when known, else the code.
  String get title {
    if (!isSheet) {
      return first.displayText.isEmpty ? '(no prompt)' : first.displayText;
    }
    for (final item in items) {
      final t = item.sheetTitle;
      if (t != null && t.trim().isNotEmpty) return t.trim();
    }
    return key!;
  }

  ExerciseType get type => first.type;
  String? get level => first.level;
  ExerciseCategory get category => first.category;

  /// Owner 2026-11-24: an HSK or Standard Course worksheet without its
  /// listening recording (no test code or assignment until it has one).
  /// Owner 2026-12-21: only when it has listening questions; a reading
  /// paper needs none, nor do questions that each have their own recording.
  bool get missingRecording =>
      isSheet &&
      category.needsRecording &&
      sectionAudioUrl == null &&
      items.any((i) => i.isListening && i.question.audioUrl.isEmpty);

  /// Owner 2026-12-21: the numbers ([numberAt]) of the questions that
  /// still need their answer; no test code or assignment until none.
  List<int> get missingAnswerNumbers => [
        for (final (i, item) in items.indexed)
          if (item.needsAnswer) numberAt(i),
      ];

  /// Questions that say why their answer is right (owner 2026-12-22).
  int get explanationCount =>
      items.where((i) => i.question.explanation.trim().isNotEmpty).length;

  /// Whether the questions carry the paper's printed numbers.
  bool get hasPaperNumbers => items.any((i) => i.paperNumber != null);

  /// The number of the question at [index]: the printed one when the paper
  /// was scanned with numbers, else its position (1-based).
  int numberAt(int index) =>
      hasPaperNumbers ? (items[index].paperNumber ?? index + 1) : index + 1;

  /// The position of the question numbered [number] ([numberAt]), or null
  /// when the worksheet has no such question (left out while proofreading).
  int? indexOfNumber(int number) {
    if (hasPaperNumbers) {
      final i = items.indexWhere((it) => it.paperNumber == number);
      return i < 0 ? null : i;
    }
    return number >= 1 && number <= items.length ? number - 1 : null;
  }

  /// The "Question type" column: HSK and Standard Course papers mix every
  /// kind of question, so they show the paper kind instead.
  String get typeLabel => switch (category) {
        ExerciseCategory.hskSimulation => 'HSK',
        ExerciseCategory.standardCourse => 'Standard Course',
        _ => type.label,
      };

  /// Part headings in sheet order, without repeats.
  List<String> get sections => [
        for (final item in items)
          if (item.section != null && item.section!.trim().isNotEmpty)
            item.section!.trim(),
      ].fold<List<String>>([], (acc, s) => acc.contains(s) ? acc : (acc..add(s)));

  /// The questions a listening recording belongs to: the listening-skill
  /// ones, or every question when the sheet has no skill split.
  List<QuestionBankItem> get listeningItems {
    final listening = items
        .where((i) => i.skillCategory == ExerciseSkillCategory.listening)
        .toList();
    return listening.isEmpty ? items : listening;
  }

  /// How the paper was read and proofread (Build 1C), if it was scanned.
  PaperProofRecord? get paperRecord {
    for (final item in items) {
      if (item.paperRecord != null) return item.paperRecord;
    }
    return null;
  }

  /// The transcript of the sheet's recording, if any.
  String? get transcript {
    for (final item in items) {
      final t = item.transcript;
      if (t != null && t.trim().isNotEmpty) return t;
    }
    return null;
  }

  /// Standard Course: the textbook text of the sheet, if any.
  String? get context {
    for (final item in items) {
      final t = item.context;
      if (t != null && t.trim().isNotEmpty) return t;
    }
    return null;
  }

  /// The listening recording attached to the sheet, if any.
  /// The answer-sheet PDF of the worksheet, if one was uploaded.
  AnswerSheetFile? get answerSheet {
    for (final item in items) {
      final a = item.answerSheet;
      if (a != null) return a;
    }
    return null;
  }

  String? get sectionAudioUrl {
    for (final item in items) {
      final url = item.sectionAudioUrl;
      if (url != null && url.isNotEmpty) return url;
    }
    return null;
  }

  /// Tags shared by the sheet, without the code itself.
  List<String> get tags => {
        for (final item in items)
          for (final t in item.tags)
            if (t != key) t,
      }.toList();

  /// Groups a flat bank into sheets and stand-alone questions. Sheets keep
  /// the order of [items] (newest first in the bank stream); inside a sheet
  /// the questions follow [QuestionBankItem.sheetIndex], else creation order.
  static List<QuestionBankSheet> group(Iterable<QuestionBankItem> items) {
    final bySheet = <String, List<QuestionBankItem>>{};
    final out = <QuestionBankSheet>[];
    for (final item in items) {
      final key = item.sheetKey;
      if (key == null) {
        out.add(QuestionBankSheet(key: null, items: [item]));
        continue;
      }
      final list = bySheet[key];
      if (list == null) {
        final fresh = [item];
        bySheet[key] = fresh;
        out.add(QuestionBankSheet(key: key, items: fresh));
      } else {
        list.add(item);
      }
    }
    for (final list in bySheet.values) {
      list.sort(_bySheetOrder);
    }
    return out;
  }

  static int _bySheetOrder(QuestionBankItem a, QuestionBankItem b) {
    final ai = a.sheetIndex, bi = b.sheetIndex;
    if (ai != null && bi != null) return ai.compareTo(bi);
    if (ai != null) return -1;
    if (bi != null) return 1;
    final ac = a.createdAt, bc = b.createdAt;
    if (ac != null && bc != null) return ac.compareTo(bc);
    return 0;
  }
}

/// Build 9 part 2: one row of the paged question bank, read from
/// `bank_sheets/{id}` (kept by the `onQuestionBankIndexed` function,
/// functions/list_index.js): a worksheet, or a stand-alone question. The
/// questions themselves are read only when the row is opened.
class BankSheetRow {
  const BankSheetRow({
    required this.id,
    required this.key,
    required this.itemId,
    required this.itemIds,
    required this.title,
    required this.type,
    required this.category,
    required this.level,
    required this.count,
    required this.usageCount,
    required this.missingRecording,
    this.missingAnswers,
    required this.creators,
  });

  final String id;

  /// The sheet code, or null for a stand-alone question.
  final String? key;

  /// The question's id when [key] is null.
  final String? itemId;
  final List<String> itemIds;
  final String title;
  final ExerciseType type;
  final ExerciseCategory category;
  final String? level;
  final int count;
  final int usageCount;
  final bool missingRecording;

  /// Questions still without their answer (owner 2026-12-21); null = not
  /// known, the row was written before they were counted.
  final int? missingAnswers;

  /// Who created the questions (`createdBy`), without repeats.
  final List<String> creators;

  bool get isSheet => key != null;
  String get code => key ?? title;

  /// The Question type column (QuestionBankSheet.typeLabel).
  String get typeLabel => switch (category) {
        ExerciseCategory.hskSimulation => 'HSK',
        ExerciseCategory.standardCourse => 'Standard Course',
        _ => type.label,
      };

  factory BankSheetRow.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return BankSheetRow(
      id: doc.id,
      key: d['key'] as String?,
      itemId: d['itemId'] as String?,
      itemIds: [for (final x in (d['itemIds'] as List? ?? const [])) '$x'],
      title: d['title'] as String? ?? '',
      type: ExerciseType.fromValue(d['type'] as String?),
      category: ExerciseCategory.fromValue(d['category'] as String?),
      level: d['level'] as String?,
      count: (d['count'] as num?)?.toInt() ?? 0,
      usageCount: (d['usageCount'] as num?)?.toInt() ?? 0,
      missingRecording: d['missingRecording'] == true,
      missingAnswers: (d['missingAnswers'] as num?)?.toInt(),
      creators: [for (final x in (d['creators'] as List? ?? const [])) '$x'],
    );
  }
}

/// An answer-sheet PDF kept with a worksheet (owner 2026-11-26), in Storage
/// at [path] (`answer_sheets/{uid}/…`, admin only: it is the key).
class AnswerSheetFile {
  const AnswerSheetFile({
    required this.path,
    required this.name,
    this.size = 0,
    this.uploadedAt,
    this.uploadedBy,
  });

  final String path;
  final String name;
  final int size;
  final DateTime? uploadedAt;
  final String? uploadedBy;

  static AnswerSheetFile? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final path = raw['path'];
    if (path is! String || path.isEmpty) return null;
    return AnswerSheetFile(
      path: path,
      name: raw['name'] as String? ?? 'answer-sheet.pdf',
      size: (raw['size'] as num?)?.toInt() ?? 0,
      uploadedAt: (raw['uploadedAt'] as Timestamp?)?.toDate(),
      uploadedBy: raw['uploadedBy'] as String?,
    );
  }

  /// [uploadedAt] is set by the server when written.
  Map<String, Object?> toMap() => {
        'path': path,
        'name': name,
        'size': size,
        'uploadedAt': FieldValue.serverTimestamp(),
        if (uploadedBy != null) 'uploadedBy': uploadedBy,
      };
}
