import 'book_page.dart';
import 'book_rows.dart';

/// A question as printed, before its answer is known.
class RawBookQuestion {
  RawBookQuestion(this.number, this.page, {this.block = 0});

  final int number;
  final int page;

  /// Which half of the package (its numbers start again at 1).
  final int block;

  String story = '';
  String text = '';

  /// Choices, or the words of the box above the question.
  List<String> options = const [];

  /// Word order: the printed parts.
  List<String> parts = [];

  /// The line the question stands on.
  double top = 0;
  double middle = 0;

  /// A picture question: where its number ends and its word starts.
  double numberRight = 0;
  double wordLeft = 0;
}

/// One package as printed.
class RawBookSheet {
  RawBookSheet(this.package, {this.title = ''});

  /// `A`, `A1`, or empty when the file has one exercise.
  final String package;
  String title;
  final List<RawBookQuestion> questions = [];

  /// Printed numbers of tasks the app has no question for.
  final List<int> leftOut = [];

  /// The page also has a small task of another kind, which is not read.
  bool extraTask = false;

  /// Lines the reader did not understand.
  final List<BookRow> unread = [];
}

/// The number at the start of a printed line (`12. …`), and what follows.
({int number, List<BookGlyph> rest})? bookNumber(List<BookGlyph> glyphs) {
  var i = 0;
  final digits = StringBuffer();
  while (i < glyphs.length && i < 3 && BookRows.isDigit(glyphs[i].text)) {
    if (i > 0 && glyphs[i].left - glyphs[i - 1].right > 7) break;
    digits.write(glyphs[i].text);
    i++;
  }
  if (digits.isEmpty || i >= glyphs.length) return null;
  if (!'.．、'.contains(glyphs[i].text)) return null;
  if (glyphs[i].left - glyphs[i - 1].right > 9) return null;
  return (number: int.parse('$digits'), rest: glyphs.sublist(i + 1));
}

/// Cuts a line at its lettered choices (`A. … B. …`). [first] is the letter
/// the line may start with. Null when it does not start with it.
List<(String, List<BookGlyph>)>? bookChoices(
  List<BookGlyph> glyphs, {
  String first = 'A',
  double gap = 9,
}) {
  final out = <(String, List<BookGlyph>)>[];
  var next = first.codeUnitAt(0);
  for (var i = 0; i < glyphs.length; i++) {
    final g = glyphs[i];
    final isNext = g.text.toUpperCase().codeUnitAt(0) == next;
    final space = i == 0 ? double.infinity : g.left - glyphs[i - 1].right;
    if (isNext && space >= gap && i + 1 < glyphs.length) {
      final after = glyphs[i + 1];
      final dotted = '.．、'.contains(after.text);
      // `A： 你要买什么` is a speaker, `A&B` a choice's words.
      if (dotted || after.left - g.right > 3) {
        if (!'：:&)）'.contains(after.text)) {
          out.add((g.text.toUpperCase(), []));
          if (dotted) i++;
          next++;
          continue;
        }
      }
    }
    if (out.isEmpty) return null;
    out.last.$2.add(g);
  }
  return out.isEmpty ? null : out;
}

final _dialogue = RegExp(r'^[\u4e00-\u9fffA-Z]{1,4}[：:]');
final _example = RegExp(r'^例如');
final _endBlank = RegExp(r'\s*[（(]\s*[)）]\s*$');

/// Isi kata: a box of words (lettered, or five words with wide spaces)
/// above the sentences with a blank.
void readWordBox(RawBookSheet sheet, List<BookRow> rows) {
  var box = <String>[];
  var block = -1;
  var asked = true;
  for (final row in rows) {
    final numbered = bookNumber(row.glyphs);
    if (numbered != null) {
      asked = true;
      sheet.questions.add(RawBookQuestion(numbered.number, row.page,
          block: block < 0 ? 0 : block)
        ..options = box
        ..text = BookRows.textOf(numbered.rest));
      continue;
    }
    if (_example.hasMatch(row.text)) continue;
    final lettered = bookChoices(row.glyphs);
    final words = lettered != null && lettered.length > 2
        ? [for (final c in lettered) BookRows.textOf(c.$2)]
        : row.text.contains(RegExp(r'[_。？！（：]'))
            ? null
            : [for (final p in row.pieces(24)) BookRows.textOf(p)];
    if (words != null && words.length > 2) {
      if (asked) {
        block++;
        box = words;
        asked = false;
      } else {
        box.addAll(words);
      }
      continue;
    }
    if (sheet.questions.isNotEmpty && asked) {
      final q = sheet.questions.last;
      q.text = '${q.text}${_dialogue.hasMatch(row.text) ? '\n' : ''}${row.text}';
    } else {
      sheet.unread.add(row);
    }
  }
}

/// Pasangkan kalimat: lettered replies in one or two columns, then numbered
/// sentences that end in ( ).
void readMatching(RawBookSheet sheet, List<BookRow> rows) {
  var options = <String, String>{};
  var block = -1;
  var asked = true;
  // Where each option of the block starts, in the order they were printed.
  var places = <(String, double)>[];
  // Words that go on under an option belong to the last one of their column.
  double columnOf(double x) => places
      .map((p) => p.$2)
      .where((left) => left <= x + 3)
      .fold<double>(0, (a, b) => a > b ? a : b);
  void goOn(List<BookGlyph> glyphs) {
    final column = columnOf(glyphs.first.left);
    final owner = places.lastWhere((p) => (p.$2 - column).abs() < 20).$1;
    options[owner] = '${options[owner]}${BookRows.textOf(glyphs)}';
  }

  // One line can hold words of both columns: it is cut where a wide gap
  // leads into the next column.
  List<List<BookGlyph>> byColumn(List<BookGlyph> glyphs) {
    final out = [<BookGlyph>[]];
    for (final (i, g) in glyphs.indexed) {
      if (i > 0 &&
          g.left - glyphs[i - 1].right >= 12 &&
          columnOf(g.left) - columnOf(out.last.first.left) > 60) {
        out.add([]);
      }
      out.last.add(g);
    }
    return [for (final part in out) if (part.isNotEmpty) part];
  }

  void close() {
    final letters = options.keys.toList()..sort();
    final list = [for (final l in letters) options[l]!];
    for (final q in sheet.questions) {
      if (q.block == block) q.options = list;
    }
  }

  for (final row in rows) {
    final numbered = bookNumber(row.glyphs);
    if (numbered != null) {
      asked = true;
      sheet.questions.add(RawBookQuestion(numbered.number, row.page,
          block: block < 0 ? 0 : block)
        ..text = BookRows.textOf(numbered.rest).replaceFirst(_endBlank, ''));
      continue;
    }
    if (_example.hasMatch(row.text)) {
      asked = true;
      continue;
    }
    final (:lead, :cells) = _optionCells(row);
    if (cells.isNotEmpty && (lead.isEmpty || places.isNotEmpty)) {
      if (asked && cells.first.$1 == 'A') {
        close();
        options = {};
        places = [];
        block++;
        asked = false;
      }
      byColumn(lead).forEach(goOn);
      for (final c in cells) {
        final parts = byColumn(c.$3);
        options[c.$1] = parts.isEmpty ? '' : BookRows.textOf(parts.first);
        places.add((c.$1, c.$2));
        parts.skip(1).forEach(goOn);
      }
      continue;
    }
    if (!asked && places.isNotEmpty) {
      byColumn(row.glyphs).forEach(goOn);
    } else if (asked && sheet.questions.isNotEmpty) {
      final q = sheet.questions.last;
      q.text = '${q.text}${row.text}'.replaceFirst(_endBlank, '');
    } else {
      sheet.unread.add(row);
    }
  }
  close();
}

/// `A. … D. …`: the letters of a line with where they stand, whatever their
/// order (the second column goes on from the first), and the words before
/// the first letter.
({List<BookGlyph> lead, List<(String, double, List<BookGlyph>)> cells})
    _optionCells(BookRow row) {
  final lead = <BookGlyph>[];
  final cells = <(String, double, List<BookGlyph>)>[];
  final gs = row.glyphs;
  for (var i = 0; i < gs.length; i++) {
    final c = gs[i].text;
    final free = i == 0 || gs[i].left - gs[i - 1].right >= 12;
    if (free &&
        c.codeUnitAt(0) >= 65 &&
        c.codeUnitAt(0) <= 72 &&
        i + 1 < gs.length &&
        '.．、'.contains(gs[i + 1].text)) {
      cells.add((c, gs[i].left, []));
      i++;
      continue;
    }
    (cells.isEmpty ? lead : cells.last.$3).add(gs[i]);
  }
  return (lead: lead, cells: cells);
}

/// Pemahaman bacaan: `1. text ★ question A B C`, or one story followed by
/// several `N. ★ question`.
void readReading(RawBookSheet sheet, List<BookRow> rows) {
  const asks = '★☆➢➤';
  var story = <BookRow>[];
  var shared = '';
  RawBookQuestion? open;
  var inChoices = false;
  var asked = false;

  String storyText() {
    final out = StringBuffer();
    final left = story
        .map((r) => r.left)
        .fold<double>(double.infinity, (a, b) => a < b ? a : b);
    for (final (i, r) in story.indexed) {
      // An indented line starts a paragraph; a line in the middle of the
      // page is the story's title.
      final starts = r.left - left > 15;
      final afterTitle = i > 0 && story[i - 1].left - left > 80;
      if (i > 0 && (starts || afterTitle)) out.write('\n');
      out.write(r.text);
    }
    return '$out';
  }

  for (final row in rows) {
    var glyphs = row.glyphs;
    final numbered = bookNumber(glyphs);
    if (numbered != null) {
      open = RawBookQuestion(numbered.number, row.page);
      sheet.questions.add(open);
      inChoices = false;
      asked = false;
      glyphs = numbered.rest;
      if (story.isNotEmpty) {
        shared = storyText();
        story = [];
      }
      if (glyphs.isEmpty) continue;
    }
    if (open == null) {
      story.add(row);
      continue;
    }
    final star = glyphs.indexWhere((g) => asks.contains(g.text));
    if (star >= 0 && !asked) {
      final before = BookRows.textOf(glyphs.take(star));
      if (numbered != null && before.isEmpty) {
        open.story = shared;
      } else {
        open.story += before;
      }
      open.text = BookRows.textOf(glyphs.skip(star + 1));
      asked = true;
      continue;
    }
    if (!asked) {
      open.story += BookRows.textOf(glyphs);
      shared = '';
      continue;
    }
    final next = String.fromCharCode(65 + open.options.length);
    final choices = bookChoices(glyphs, first: next);
    if (choices != null) {
      inChoices = true;
      open.options = [
        ...open.options,
        for (final c in choices) BookRows.textOf(c.$2),
      ];
      continue;
    }
    if (!inChoices) {
      open.text += row.text;
      continue;
    }
    story.add(row);
    open = null;
  }
  sheet.unread.addAll(story);
}

/// Tes kosakata: `1. Sebuah wajah = ____ = ____`.
void readVocabulary(RawBookSheet sheet, List<BookRow> rows) {
  for (final row in rows) {
    final numbered = bookNumber(row.glyphs);
    if (numbered == null) {
      if (!row.compact.contains('PINYIN')) sheet.unread.add(row);
      continue;
    }
    final at = numbered.rest.indexWhere((g) => g.text == '=');
    if (at <= 0) {
      sheet.unread.add(row);
      continue;
    }
    sheet.questions.add(RawBookQuestion(numbered.number, row.page)
      ..text = BookRows.textOf(numbered.rest.take(at)));
  }
}

/// Menyusun kalimat: words with wide spaces between them, over a line of
/// underscores.
void readWordOrder(RawBookSheet sheet, List<BookRow> rows) {
  List<String> partsOf(Iterable<BookGlyph> glyphs) => [
        for (final p in BookRows.split([
          for (final g in glyphs)
            if (!BookRows.isBlankMark(g.text)) g,
        ], 13))
          BookRows.textOf(p),
      ];

  for (final row in rows) {
    final numbered = bookNumber(row.glyphs);
    if (numbered != null) {
      sheet.questions.add(RawBookQuestion(numbered.number, row.page)
        ..parts = partsOf(numbered.rest));
    } else if (row.glyphs.every((g) => BookRows.isBlankMark(g.text))) {
      continue;
    } else if (sheet.questions.isNotEmpty) {
      sheet.questions.last.parts.addAll(partsOf(row.glyphs));
    } else {
      sheet.unread.add(row);
    }
  }
}

/// Buat kalimat sesuai gambar: number, picture, the word to use.
void readPictureSentences(RawBookSheet sheet, List<BookRow> rows) {
  for (final row in rows) {
    final numbered = bookNumber(row.glyphs);
    if (numbered == null) {
      sheet.unread.add(row);
      continue;
    }
    final word = [
      for (final g in numbered.rest)
        if (!BookRows.isBlankMark(g.text) && !'：:'.contains(g.text)) g,
    ];
    if (word.isEmpty) {
      sheet.unread.add(row);
      continue;
    }
    sheet.questions.add(RawBookQuestion(numbered.number, row.page)
      ..text = BookRows.textOf(word)
      ..top = row.top
      ..middle = row.middle
      ..numberRight = row
          .glyphs[row.glyphs.length - numbered.rest.length - 1].right
      ..wordLeft = word.first.left);
  }
}
