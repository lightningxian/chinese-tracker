import 'package:chinese_tracker/services/exercise_book/book_page.dart';

/// Draws a made-up Exercise Book page: characters with the tight boxes a PDF
/// gives them, so the reader is tested without a PDF. An A4 page, in points.
class BookPageBuilder {
  BookPageBuilder(this.number);

  final int number;
  static const width = 595.3;
  static const height = 841.9;

  final List<BookGlyph> _glyphs = [];

  BookPage build() => BookPage(
        number: number,
        width: width,
        height: height,
        glyphs: List.of(_glyphs),
      );

  /// One printed line: texts by the x where they start. [y] is the middle of
  /// its characters, [gap] the room between two of them and [space] the room
  /// a space makes. Spaces themselves are not drawn.
  void row(
    double y,
    Map<double, String> columns, {
    double size = 14,
    double? gap,
    double? space,
  }) {
    for (final MapEntry(key: x, value: text) in columns.entries) {
      _text(x, y, text, size, gap ?? size * 0.08, space ?? size * 0.38);
    }
  }

  /// The book's name at the top right of a page, in small letters.
  void header(String name) => row(28, {470: name}, size: 7);

  /// The small pinyin printed above the characters of the line at [y].
  void pinyinOver(double y, Map<double, String> columns) =>
      row(y - 11.5, columns, size: 8);

  void _text(double x, double y, String text, double size, double gap,
      double space) {
    var at = x;
    for (final char in text.split('')) {
      if (char == ' ') {
        at += space - gap;
        continue;
      }
      final (width, top, bottom) = _box(char);
      _glyphs.add(BookGlyph(
        char,
        at,
        y + top * size,
        at + width * size,
        y + bottom * size,
      ));
      at += width * size + gap;
    }
  }

  /// Width, top and bottom of a character for size 1, measured from the
  /// middle of the line.
  static (double, double, double) _box(String c) {
    const base = 0.36;
    if (c == '一') return (0.88, -0.09, 0.09);
    if ('，,、'.contains(c)) return (0.19, 0.25, 0.55);
    if (c == '。') return (0.26, 0.16, 0.42);
    if (c == '.') return (0.12, base - 0.12, base);
    if ('：:'.contains(c)) return (0.14, base - 0.48, base);
    if ('？?！!'.contains(c)) return (0.36, -0.42, base);
    if ('（）()'.contains(c)) return (0.27, -0.46, 0.46);
    if (c == '_') return (0.55, 0.4, 0.45);
    if (c == '—') return (1.0, -0.03, 0.03);
    if (c == '-') return (0.24, 0.05, 0.1);
    if (c == '=') return (0.45, -0.08, 0.2);
    if (c == '/') return (0.42, -0.45, 0.45);
    if ('★➢'.contains(c)) return (0.85, -0.3, 0.3);
    if ('il'.contains(c)) return (0.12, base - 0.72, base);
    if ('gpqyj'.contains(c)) return (0.4, base - 0.48, base + 0.2);
    if ('bdfhkt'.contains(c)) return (0.4, base - 0.72, base);
    if (RegExp('[a-z]').hasMatch(c)) return (0.42, base - 0.48, base);
    if (RegExp(r'\p{Script=Han}', unicode: true).hasMatch(c)) {
      return (0.92, -0.46, 0.46);
    }
    // Capitals, digits, pinyin vowels with their tone mark.
    return (0.45, base - 0.7, base);
  }
}
