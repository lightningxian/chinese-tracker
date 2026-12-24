import 'dart:typed_data';

import '../../core/utils/pdf_engine.dart';

/// One printed character of a PDF page with its place, measured from the top
/// left corner in PDF points.
class BookGlyph {
  const BookGlyph(this.text, this.left, this.top, this.right, this.bottom);

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get middleX => (left + right) / 2;
  double get middleY => (top + bottom) / 2;
}

/// The text of one PDF page as printed characters (no picture reading): the
/// centre's Exercise Books are made on the computer, so their text is exact.
class BookPage {
  const BookPage({
    required this.number,
    required this.width,
    required this.height,
    required this.glyphs,
  });

  /// 1-based page of the file.
  final int number;
  final double width;
  final double height;
  final List<BookGlyph> glyphs;

  /// Every page of [bytes] (the first [maxPages]). A page without a text
  /// layer has no glyphs.
  static Future<List<BookPage>> read(
    Uint8List bytes, {
    int? maxPages,
    void Function(int page, int count)? onPage,
  }) async {
    final doc = await openPdfData(bytes);
    try {
      final out = <BookPage>[];
      for (final (i, page)
          in doc.pages.take(maxPages ?? doc.pages.length).indexed) {
        onPage?.call(i + 1, doc.pages.length);
        final raw = await page.loadText();
        final glyphs = <BookGlyph>[];
        if (raw != null) {
          final text = raw.fullText;
          final count =
              text.length < raw.charRects.length ? text.length : raw.charRects.length;
          for (var k = 0; k < count; k++) {
            final r = raw.charRects[k];
            glyphs.add(BookGlyph(text[k], r.left, page.height - r.top, r.right,
                page.height - r.bottom));
          }
        }
        out.add(BookPage(
          number: i + 1,
          width: page.width,
          height: page.height,
          glyphs: glyphs,
        ));
      }
      return out;
    } finally {
      await doc.dispose();
    }
  }
}
