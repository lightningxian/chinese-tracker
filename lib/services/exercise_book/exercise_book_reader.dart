import '../../core/utils/answer_key_parser.dart';
import '../../models/exercise.dart';
import '../../models/exercise_category.dart';
import '../../models/exercise_skill_category.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';
import 'book_forms.dart';
import 'book_key.dart';
import 'book_page.dart';
import 'book_rows.dart';
import 'book_stories.dart';
import 'exercise_book.dart';

/// Reads one of the centre's Exercise Books (owner 2026-12-24) from the
/// PDF's own text: which book it is, its packages, their questions and the
/// answers of the KUNCI JAWABAN pages. Nothing is guessed: what does not fit
/// is saved without an answer and listed on the check page.
///
/// Pure code on [BookPage]s, so it is tested without a PDF.
abstract final class ExerciseBookReader {
  static final _header = RegExp(
      r'EXERCISEBOOK(\d)[-–](READING|WRITING|LISTENING|SPEAKING)?0*(\d{1,2})');
  static final _part = RegExp(r'^PART([IVX]+)$');
  static final _package = RegExp(r'\(([A-Z]\d{0,2})\)$');
  static final _storyHeading = RegExp(r'^CERITA(\d{1,2})(?!\d)');
  static final _footer =
      RegExp(r'^(\d{1,2}[A-Z]{3,9}\d{4}(\d{1,3})?|\d{1,3})$');

  static const _titles = {
    'TULISKATA': (BookForm.wordBox, 'Tulis Kata', 'WRT'),
    'ISIKATA': (BookForm.wordBox, 'Isi Kata', ''),
    'PASANGKANKALIMAT': (BookForm.matching, 'Pasangkan Kalimat', ''),
    'PEMAHAMANBACAAN': (BookForm.reading, 'Pemahaman Bacaan', ''),
    'MENYUSUNKALIMAT': (BookForm.wordOrder, 'Menyusun Kalimat', 'WRT'),
    'KALIMATSESUAIDENGANGAMBAR': (
      BookForm.pictureSentence,
      'Kalimat Sesuai Gambar',
      'WRT'
    ),
    'TESKOSAKATA': (BookForm.vocabulary, 'Tes Kosakata', 'WRT'),
  };

  /// `EB2-4` when the first pages carry an Exercise Book heading, else null:
  /// the quick look Scan paper takes before it reads a file any other way.
  static String? codeOf(List<BookPage> pages) => _head(pages)?.code;

  /// The book, or null when [pages] are not an Exercise Book the reader
  /// knows. [answers] is a separate answer PDF, if one was chosen.
  static ExerciseBook? read(List<BookPage> pages, {List<BookPage>? answers}) {
    final head = _head(pages);
    if (head == null) return null;

    final sheets = <String, RawBookSheet>{};
    final keys = <String, BookKey>{};
    final words = <String, Map<int, (String, String)>>{};
    final unread = <int>{};
    BookForm? form;
    var name = '';
    var typing = false;
    var stories = 0;

    // A file whose pages carry no exercise title is the book of stories.
    final layouts = [for (final p in pages) _Layout(p)];
    final titled = layouts.any((l) => l.body.any((r) => _titleOf(r) != null));

    var package = '';
    var pending = <BookRow>[];
    void flush() {
      if (pending.isEmpty || form == null) return;
      final sheet =
          sheets.putIfAbsent(package, () => RawBookSheet(package));
      switch (form) {
        case BookForm.wordBox:
          readWordBox(sheet, pending);
        case BookForm.matching:
          readMatching(sheet, pending);
        case BookForm.reading:
          readReading(sheet, pending);
        case BookForm.vocabulary:
          readVocabulary(sheet, pending);
        case BookForm.wordOrder:
          readWordOrder(sheet, pending);
        case BookForm.pictureSentence:
          readPictureSentences(sheet, pending);
        case BookForm.stories:
          break;
      }
      pending = [];
    }

    for (final layout in layouts) {
      if (layout.body.isEmpty) {
        unread.add(layout.page.number);
        continue;
      }
      if (layout.isKey) {
        _readKey(layout.body, keys, words);
        continue;
      }
      if (!titled) {
        // Cerita 3 is the third page, also when page 2 could not be read.
        stories++;
        final story = readStoryPage(layout.page, layout.glyphs);
        if (story == null || story.questions.isEmpty) {
          unread.add(layout.page.number);
        } else {
          form = BookForm.stories;
          name = 'Bacaan Pendek';
          sheets['$stories'] = story;
        }
        continue;
      }
      for (final row in layout.body) {
        final title = _titleOf(row);
        if (title != null) {
          flush();
          form = title.$1;
          name = title.$2;
          typing = title.$3 == 'WRT';
          package = _package.firstMatch(row.compact)?.group(1) ?? '';
          continue;
        }
        if (form == null || _isInstruction(row)) continue;
        pending.add(row);
      }
    }
    flush();
    if (form == null || sheets.isEmpty) return null;

    var otherBook = false;
    if (answers != null) {
      final theirs = _head(answers);
      if (theirs != null && theirs.code != head.code) {
        otherBook = true;
      } else {
        final theirKeys = <String, BookKey>{};
        final theirWords = <String, Map<int, (String, String)>>{};
        for (final p in answers) {
          _readKey(_Layout(p).body, theirKeys, theirWords);
        }
        // The chosen PDF first; the book's own key pages fill its gaps.
        for (final MapEntry(key: package, value: key) in theirKeys.entries) {
          keys[package] = key.or(keys[package]);
        }
        for (final MapEntry(key: package, value: list) in theirWords.entries) {
          words[package] = {...?words[package], ...list};
        }
      }
    }

    final bookTitle = 'Exercise Book ${head.name} · $name';
    final out = <BookSheet>[];
    for (final MapEntry(key: place, value: raw) in sheets.entries) {
      if (raw.questions.isEmpty) continue;
      unread.addAll([for (final r in raw.unread) if (r.hasHanzi) r.page]);
      if (form == BookForm.vocabulary) {
        out.addAll(_vocabularySheets(
            raw, head, name, words[raw.package] ?? const {}));
        continue;
      }
      final mark = form == BookForm.stories
          ? place.padLeft(2, '0')
          : raw.package;
      final builder = _SheetBuilder(
        raw: raw,
        form: form,
        code: mark.isEmpty ? head.code : '${head.code}-$mark',
        // The package first: a list cuts long titles at the end.
        title: mark.isEmpty
            ? bookTitle
            : 'Exercise Book ${head.name} ($mark) · '
                '${form == BookForm.stories ? raw.title : name}',
        level: head.level,
        bookTitle: 'Exercise Book ${head.name}',
        skill: typing
            ? ExerciseSkillCategory.typing
            : ExerciseSkillCategory.reading,
        key: keys[form == BookForm.stories ? place : raw.package],
      );
      out.add(builder.build());
    }
    if (out.isEmpty) return null;
    return ExerciseBook(
      code: head.code,
      title: bookTitle,
      level: head.level,
      form: form,
      sheets: out,
      unreadPages: unread.toList()..sort(),
      keyFromOtherBook: otherBook,
    );
  }

  static ({String code, String name, String level})? _head(
      List<BookPage> pages) {
    for (final page in pages.take(3)) {
      final rows = BookRows.of(page.number, page.glyphs);
      String? part;
      for (final r in rows.take(6)) {
        part ??= _part.firstMatch(r.compact)?.group(1);
      }
      for (final r in rows.take(8)) {
        final m = _header.firstMatch(r.compact);
        if (m == null) continue;
        final book = m.group(1)!;
        final kind = m.group(2);
        final n = m.group(3)!;
        final number = kind == null ? n : n.padLeft(2, '0');
        final later = part == null || part == 'I' ? '' : part;
        return (
          code: 'EB$book-${kind == null ? '' : kind[0]}$number$later',
          name: '$book${kind == null ? '-$number' : ' ${_name(kind)} $number'}'
              '${later.isEmpty ? '' : ' Part $later'}',
          level: 'HSK $book',
        );
      }
    }
    return null;
  }

  static String _name(String capitals) =>
      '${capitals[0]}${capitals.substring(1).toLowerCase()}';

  static (BookForm, String, String)? _titleOf(BookRow row) {
    if (row.hasHanzi) return null;
    for (final e in _titles.entries) {
      if (row.compact.contains(e.key)) return e.value;
    }
    return null;
  }

  /// A line that explains the exercise (Indonesian, English, or 第1-30题).
  static bool _isInstruction(BookRow row) {
    if (RegExp(r'^第[\d\-–—~]+题').hasMatch(row.compact)) return true;
    return !row.hasHanzi &&
        bookNumber(row.glyphs) == null &&
        RegExp(r'[A-Z]{5}').hasMatch(row.compact);
  }

  static void _readKey(
    List<BookRow> rows,
    Map<String, BookKey> keys,
    Map<String, Map<int, (String, String)>> words,
  ) {
    var package = '';
    var group = <BookRow>[];
    void close() {
      if (group.isEmpty) return;
      for (final e in BookKeyReader.read(group, package).entries) {
        keys[e.key] = keys[e.key]?.then(e.value) ?? e.value;
      }
      group = [];
    }

    for (final row in rows) {
      final heading = _storyHeading.firstMatch(row.compact);
      if (heading != null) {
        close();
        package = heading.group(1)!.replaceFirst(RegExp(r'^0'), '');
        continue;
      }
      if (row.compact.contains('KUNCI') || _titleOf(row) != null) {
        close();
        package = _package.firstMatch(row.compact)?.group(1) ?? package;
        continue;
      }
      final numbered = bookNumber(row.glyphs);
      if (numbered != null) {
        final parts = BookRows.textOf(numbered.rest).split('=');
        if (parts.length == 3) {
          final list = words.putIfAbsent(package, () => {});
          final word = (parts[1].trim(), parts[2].trim());
          // The same number twice with other words: which one is not known.
          list[numbered.number] =
              (list[numbered.number] ?? word) == word ? word : ('', '');
          continue;
        }
      }
      group.add(row);
    }
    close();
  }

  /// The words of a vocabulary test make two worksheets: type the hanzi and
  /// type the pinyin.
  static List<BookSheet> _vocabularySheets(
    RawBookSheet raw,
    ({String code, String name, String level}) head,
    String name,
    Map<int, (String, String)> words,
  ) {
    BookSheet sheet(ExerciseType type, String mark, String title) {
      final code = [head.code, if (raw.package.isNotEmpty) raw.package, mark]
          .join('-');
      final package = raw.package.isEmpty ? '' : '${raw.package}, ';
      final sheetTitle = 'Exercise Book ${head.name} ($package$title) · $name';
      final questions = <BookQuestion>[];
      final missing = <int>[];
      for (final (i, q) in raw.questions.indexed) {
        final word = words[q.number];
        final value = word == null
            ? ''
            : type == ExerciseType.typeHanzi
                ? word.$2
                : word.$1;
        final accepted = {
          for (final a in value.split(RegExp(r'\s*[/／]\s*')))
            if (a.trim().isNotEmpty) a.trim(),
        }.toList();
        if (accepted.isEmpty) missing.add(i + 1);
        questions.add(BookQuestion(
          printedNumber: q.number,
          page: q.page,
          text: q.text,
          item: QuestionBankItem(
            id: '',
            ownerId: '',
            type: type,
            question: ExerciseQuestion(prompt: q.text, options: accepted),
            skillCategory: ExerciseSkillCategory.typing,
            level: head.level,
            category: ExerciseCategory.exercise,
            tags: ['Exercise Book ${head.name}'],
            sheetCode: code,
            sheetTitle: sheetTitle,
            sheetIndex: i,
            keyMissing: accepted.isEmpty,
          ),
        ));
      }
      final gaps = _gapsIn([for (final q in raw.questions) q.number]);
      return BookSheet(
        code: code,
        title: sheetTitle,
        form: BookForm.vocabulary,
        questions: questions,
        keyCount: words.isEmpty ? null : words.length,
        issues: [
          if (gaps.isNotEmpty) BookIssue(BookIssueKind.missingQuestion, gaps),
          if (words.isNotEmpty && missing.isNotEmpty)
            BookIssue(BookIssueKind.missingAnswer, missing),
        ],
      );
    }

    return [
      sheet(ExerciseType.typeHanzi, 'HZ', '汉字'),
      sheet(ExerciseType.typePinyin, 'PY', '拼音'),
    ];
  }

  /// Numbers jumped over in [numbers]; a number that is not higher than the
  /// one before starts a new part.
  static List<int> _gapsIn(List<int> numbers) {
    final out = <int>[];
    var last = numbers.isEmpty ? 0 : numbers.first - 1;
    for (final n in numbers) {
      if (n <= last) last = 0;
      for (var k = last + 1; k < n; k++) {
        out.add(k);
      }
      last = n;
    }
    return out;
  }
}

/// A page without its header (book name) and footer (date, page number).
class _Layout {
  _Layout(this.page) {
    // Drop pinyin only where a whole line of it stands above the characters.
    final rows = BookRows.of(page.number, page.glyphs, dropPinyin: true);
    for (final r in rows) {
      final edge = r.middle < page.height * 0.06 &&
          (ExerciseBookReader._header.hasMatch(r.compact) ||
              ExerciseBookReader._part.hasMatch(r.compact));
      final foot = r.middle > page.height * 0.935 &&
          !r.hasHanzi &&
          ExerciseBookReader._footer.hasMatch(r.compact);
      if (edge || foot) {
        _outside.addAll(r.glyphs);
      } else {
        body.add(r);
      }
    }
  }

  final BookPage page;
  final List<BookRow> body = [];
  final Set<BookGlyph> _outside = {};

  /// The characters of the page itself.
  List<BookGlyph> get glyphs =>
      [for (final g in page.glyphs) if (!_outside.contains(g)) g];

  bool get isKey => body.take(4).any((r) => r.compact.contains('KUNCI'));
}

/// Turns one printed package and its key into questions for the bank.
class _SheetBuilder {
  _SheetBuilder({
    required this.raw,
    required this.form,
    required this.code,
    required this.title,
    required this.level,
    required this.bookTitle,
    required this.skill,
    required this.key,
  });

  final RawBookSheet raw;
  final BookForm form;
  final String code;
  final String title;
  final String level;
  final String bookTitle;
  final ExerciseSkillCategory skill;
  final BookKey? key;

  final _missing = <int>[];
  final _unmatched = <int>[];
  final _short = <int>[];
  final _used = <BookKeyEntry>{};

  static String _bare(String s) => s.replaceAll(RegExp(r'\s'), '');

  BookSheet build() {
    final questions = <BookQuestion>[];
    final numbers = [for (final q in raw.questions) q.number];
    final restarts = numbers.toSet().length < numbers.length;
    final most = raw.questions.fold<int>(
        0, (m, q) => q.options.length > m ? q.options.length : m);
    var part = 0;
    for (final (i, q) in raw.questions.indexed) {
      if (i > 0 && q.number <= numbers[i - 1]) part++;
      final block = numbers.take(i).where((n) => n == q.number).length;
      final entry = key?.at(q.number, block: block);
      if (entry != null) _used.add(entry);
      if (form == BookForm.reading || form == BookForm.stories) {
        if (q.options.length < most) _short.add(i + 1);
      }
      questions.add(_question(i, q, entry, restarts ? part : null));
    }
    final extra = [
      for (final e in key?.entries ?? const <BookKeyEntry>[])
        if (!_used.contains(e)) e.number,
    ];
    final gaps = ExerciseBookReader._gapsIn(numbers)
        .where((n) => !raw.leftOut.contains(n))
        .toList();
    return BookSheet(
      code: code,
      title: title,
      form: form,
      questions: questions,
      keyCount: form == BookForm.pictureSentence ? null : key?.length,
      issues: [
        for (final (kind, list) in [
          (BookIssueKind.missingQuestion, gaps),
          (BookIssueKind.missingChoices, _short),
          (BookIssueKind.missingAnswer, _missing),
          (BookIssueKind.answerNotMatched, _unmatched),
          (BookIssueKind.extraAnswers, extra),
          (BookIssueKind.leftOut, [...raw.leftOut]..sort()),
        ])
          if (list.isNotEmpty) BookIssue(kind, list),
        if (raw.extraTask && raw.leftOut.isEmpty)
          const BookIssue(BookIssueKind.extraTask, []),
      ],
    );
  }

  static const _parts = ['第一部分', '第二部分', '第三部分', '第四部分', '第五部分'];

  BookQuestion _question(
      int i, RawBookQuestion q, BookKeyEntry? entry, int? part) {
    final position = i + 1;
    var known = false;
    late final ExerciseType type;
    late final ExerciseQuestion question;
    BookPictureSpot? spot;

    switch (form) {
      case BookForm.wordBox ||
            BookForm.matching ||
            BookForm.reading ||
            BookForm.stories:
        type = switch (form) {
          BookForm.wordBox => ExerciseType.readingCloze,
          BookForm.matching => ExerciseType.matching,
          _ => ExerciseType.multipleChoice,
        };
        var index = entry?.choice ??
            (entry == null
                ? -1
                : q.options.indexWhere((o) => _bare(o) == _bare(entry.value)));
        if (index >= q.options.length) index = -1;
        known = index >= 0;
        question = ExerciseQuestion(
          prompt: q.story.isEmpty ? q.text : '${q.story}\n\n${q.text}',
          options: q.options,
          correctIndex: known ? index : 0,
        );
      case BookForm.wordOrder:
        type = ExerciseType.composeSentences;
        final order = entry == null
            ? null
            : AnswerKeyParser.wordOrder(q.parts, entry.value);
        known = order != null;
        question = ExerciseQuestion(
          prompt: '',
          segments: order?.order ?? q.parts,
          altOrders: order?.also ?? const [],
        );
      case BookForm.pictureSentence:
        type = ExerciseType.pictureSentence;
        known = true;
        question = ExerciseQuestion(prompt: '', keyword: q.text);
        spot = _spot(i, q);
      case BookForm.vocabulary:
        throw StateError('vocabulary has its own builder');
    }
    if (!known && key != null) {
      (entry == null ? _missing : _unmatched).add(position);
    }
    return BookQuestion(
      printedNumber: q.number,
      page: q.page,
      story: q.story,
      text: q.text,
      pictureSpot: spot,
      item: QuestionBankItem(
        id: '',
        ownerId: '',
        type: type,
        question: question,
        skillCategory: skill,
        level: level,
        category: ExerciseCategory.exercise,
        tags: [bookTitle],
        sheetCode: code,
        sheetTitle: title,
        sheetIndex: i,
        section: part == null || part >= _parts.length ? null : _parts[part],
        keyMissing: !known,
      ),
    );
  }

  /// The picture stands between the number and the word, above the word's
  /// line and below the question before.
  BookPictureSpot _spot(int i, RawBookQuestion q) {
    final before = i > 0 && raw.questions[i - 1].page == q.page
        ? raw.questions[i - 1].middle + 7
        : 64.0;
    return BookPictureSpot(q.page, q.numberRight + 0.5, before,
        q.wordLeft - 2, q.middle + 6);
  }
}
