import 'dart:math' as math;

import 'book_page.dart';

/// One printed line of a page: characters from left to right.
class BookRow {
  BookRow(this.page, this.glyphs, this.middle)
      : top = glyphs.map((g) => g.top).reduce(math.min),
        bottom = glyphs.map((g) => g.bottom).reduce(math.max);

  final int page;
  final List<BookGlyph> glyphs;

  /// Middle of the line's big characters, from the top of the page.
  final double middle;
  final double top;
  final double bottom;

  double get left => glyphs.first.left;
  double get right => glyphs.last.right;

  late final String text = BookRows.textOf(glyphs);

  /// The text without any spaces, in capitals: titles are printed with wide
  /// letters ("LAT IH A N").
  late final String compact =
      glyphs.map((g) => g.text).join().toUpperCase();

  bool get hasHanzi => glyphs.any((g) => BookRows.isHanzi(g.text));

  /// Pieces of the line with at least [gap] points of space between them.
  List<List<BookGlyph>> pieces(double gap) => BookRows.split(glyphs, gap);

  @override
  String toString() => 'p$page ${middle.round()} x${left.round()} $text';
}

/// Puts the characters of a page back into lines. The PDF gives a tight box
/// around every character, so a comma or 一 has its own height and place.
abstract final class BookRows {
  static bool isHanzi(String c) {
    final u = c.codeUnitAt(0);
    return u >= 0x2E80 && u <= 0x2FDF ||
        u == 0x3007 ||
        u >= 0x3400 && u <= 0x9FFF ||
        u >= 0xF900 && u <= 0xFAFF;
  }

  static bool isDigit(String c) {
    final u = c.codeUnitAt(0);
    return u >= 0x30 && u <= 0x39;
  }

  /// A letter of the alphabet, with or without a tone mark (pinyin).
  static bool isLatin(String c) {
    final u = c.codeUnitAt(0);
    return u >= 0x41 && u <= 0x5A ||
        u >= 0x61 && u <= 0x7A ||
        u >= 0xC0 && u <= 0x24F ||
        u >= 0x250 && u <= 0x2AF ||
        u >= 0x300 && u <= 0x36F ||
        u >= 0x1E00 && u <= 0x1EFF;
  }

  /// A sign of the PDF's own font (a ribbon, a bullet), not a character.
  static bool _isPrivate(String c) {
    final u = c.codeUnitAt(0);
    return u >= 0xE000 && u <= 0xF8FF;
  }

  static bool isBlankMark(String c) =>
      c == '_' || c == '＿' || c == '—' || c == '–' || c == '─';

  /// Lines of [glyphs]. [dropPinyin] leaves out the small pinyin printed
  /// above the characters.
  static List<BookRow> of(int page, Iterable<BookGlyph> glyphs,
      {bool dropPinyin = false}) {
    final all = [
      for (final g in glyphs)
        if (g.text.trim().isNotEmpty && g.width > 0 && !_isPrivate(g.text)) g,
    ];
    final lines = <_Line>[];

    // 1. The hanzi make the lines.
    final hanzi = [
      for (final g in all)
        if (isHanzi(g.text) && g.height >= 5) g,
    ]..sort((a, b) => a.middleY.compareTo(b.middleY));
    for (final g in hanzi) {
      final last = lines.lastOrNull;
      if (last != null && (g.middleY - last.middle).abs() <= 4.5) {
        last.add(g);
      } else {
        lines.add(_Line(g));
      }
    }
    final hanziLines = [...lines];

    // 2. Letters and digits join the hanzi line they stand in, or make
    //    lines of their own.
    final letters = [
      for (final g in all)
        if ((isLatin(g.text) || isDigit(g.text))) g,
    ]..sort((a, b) => a.middleY.compareTo(b.middleY));
    final others = <_Line>[];
    for (final g in letters) {
      final home = _nearest(hanziLines, g, 1.5);
      if (home != null) {
        home.extra.add(g);
        continue;
      }
      final last = others.lastOrNull;
      if (last != null && (g.middleY - last.middle).abs() <= 4.5) {
        last.add(g);
      } else {
        others.add(_Line(g));
      }
    }
    lines.addAll(others);

    // 3. Punctuation, blanks and flat characters (一) join the nearest line.
    for (final g in all) {
      final flat = isHanzi(g.text) && g.height < 5;
      if (!flat && (isHanzi(g.text) || isLatin(g.text) || isDigit(g.text))) {
        continue;
      }
      final home = _nearest(lines, g, 7);
      if (home != null) {
        home.extra.add(g);
      } else {
        lines.add(_Line(g));
      }
    }

    final rows = [
      for (final l in lines)
        BookRow(
          page,
          [...l.glyphs, ...l.extra]..sort((a, b) => a.left.compareTo(b.left)),
          l.middle,
        ),
    ]..sort((a, b) => a.middle.compareTo(b.middle));
    if (!dropPinyin) return rows;
    return [
      for (final (i, r) in rows.indexed)
        if (!_isPinyinOver(r, i + 1 < rows.length ? rows[i + 1] : null)) r,
    ];
  }

  static _Line? _nearest(List<_Line> lines, BookGlyph g, double reach) {
    _Line? best;
    var bestAway = reach;
    for (final l in lines) {
      final m = g.middleY;
      final away = m < l.top
          ? l.top - m
          : m > l.bottom
              ? m - l.bottom
              : 0.0;
      if (away < bestAway ||
          best != null &&
              away == bestAway &&
              (m - l.middle).abs() < (m - best.middle).abs()) {
        best = l;
        bestAway = away;
      }
    }
    return best;
  }

  static bool _isPinyinOver(BookRow row, BookRow? next) {
    if (next == null || row.hasHanzi || !next.hasHanzi) return false;
    if (!row.glyphs.any((g) => isLatin(g.text))) return false;
    if (next.middle - row.middle > 17) return false;
    final letters = [
      for (final g in row.glyphs)
        if (isLatin(g.text)) g.height,
    ]..sort();
    final big = [
      for (final g in next.glyphs)
        if (isHanzi(g.text)) g.height,
    ]..sort();
    return letters[letters.length ~/ 2] < big.last * 0.62;
  }

  /// [glyphs] (left to right) cut where the space is at least [gap].
  static List<List<BookGlyph>> split(List<BookGlyph> glyphs, double gap) {
    final out = <List<BookGlyph>>[];
    double? edge;
    for (final g in glyphs) {
      if (edge == null || g.left - edge >= gap) {
        out.add([g]);
      } else {
        out.last.add(g);
      }
      edge = edge == null ? g.right : math.max(edge, g.right);
    }
    return out;
  }

  /// The text of a line. Chinese is written without spaces; words in the
  /// Latin alphabet keep theirs. A run of underscores is one blank.
  static String textOf(Iterable<BookGlyph> glyphs) {
    final out = StringBuffer();
    BookGlyph? last;
    for (final g in glyphs) {
      if (last != null) {
        final gap = g.left - last.right;
        final size = math.max(math.max(g.height, last.height), 6);
        final words = _wordish(last.text) && _wordish(g.text) ||
            last.text == ')' && isLatin(g.text) ||
            '.,:!?'.contains(last.text) && isLatin(g.text);
        final digits = isDigit(last.text) && isDigit(g.text);
        // Loosely printed letters stand up to 2.2 points apart, words at
        // least 3.4.
        if (words && !digits && gap > math.max(size * 0.24, 2.7)) {
          out.write(' ');
        }
      }
      out.write(g.text);
      last = g;
    }
    return out
        .toString()
        // Pinyin beside a character, printed letter by letter: (b à o).
        .replaceAllMapped(RegExp(r'\((\p{L}(?: \p{L})+)\)', unicode: true),
            (m) => '(${m[1]!.replaceAll(' ', '')})')
        .replaceAll(RegExp(r'[_＿]{2,}'), '____')
        .replaceAll(RegExp(r'（\s*）|\(\s*\)|（\s*\)|\(\s*）'), '（ ）')
        .trim();
  }

  static bool _wordish(String c) =>
      isLatin(c) || isDigit(c) || c == '/' || c == '(' || c == '&' || c == '=';
}

class _Line {
  _Line(BookGlyph g)
      : glyphs = [g],
        middle = g.middleY,
        top = g.top,
        bottom = g.bottom;

  final List<BookGlyph> glyphs;
  final List<BookGlyph> extra = [];
  double middle;
  double top;
  double bottom;

  void add(BookGlyph g) {
    glyphs.add(g);
    middle += (g.middleY - middle) / glyphs.length;
    top = math.min(top, g.top);
    bottom = math.max(bottom, g.bottom);
  }
}
