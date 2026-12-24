import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import '../../core/utils/pdf_engine.dart';
import 'exercise_book.dart';

/// Cuts the pictures of an Exercise Book out of its pages (Kalimat sesuai
/// gambar): each question's [BookPictureSpot] is drawn from the PDF, in
/// colour, and its white border taken off.
abstract final class BookPictures {
  /// Pixels per PDF point: a picture 125 points wide becomes 500 pixels.
  static const scale = 4.0;

  /// The book with its pictures. A spot with nothing drawn in it becomes a
  /// [BookIssueKind.missingPicture] on its worksheet.
  static Future<ExerciseBook> cut(
    ExerciseBook book,
    Uint8List pdf, {
    void Function(int done, int count)? onPicture,
  }) async {
    final spots = [
      for (final s in book.sheets)
        for (final (i, q) in s.questions.indexed)
          if (q.pictureSpot case final spot?) (s.code, i, spot),
    ];
    if (spots.isEmpty) return book;
    final found = <(String, int), Uint8List>{};
    final papers = <int, List<img.Color>>{};
    final doc = await openPdfData(pdf);
    try {
      for (final (n, (code, i, spot)) in spots.indexed) {
        onPicture?.call(n + 1, spots.length);
        final page = doc.pages[spot.page - 1];
        final paper = papers[spot.page] ??= await _paperOf(page, spot.right);
        final width = ((spot.right - spot.left) * scale).round();
        final height = ((spot.bottom - spot.top) * scale).round();
        if (width < 8 || height < 8) continue;
        final drawn = await page.render(
          x: (spot.left * scale).round(),
          y: (spot.top * scale).round(),
          width: width,
          height: height,
          fullWidth: page.width * scale,
          fullHeight: page.height * scale,
          backgroundColor: 0xffffffff,
        );
        if (drawn == null) continue;
        final picture = trim(_image(drawn), paper: paper);
        if (picture != null) {
          found[(code, i)] = img.encodeJpg(picture, quality: 85);
        }
      }
    } finally {
      await doc.dispose();
    }
    return book.withPictures(found);
  }

  static img.Image _image(PdfImage drawn) {
    final image = img.Image.fromBytes(
      width: drawn.width,
      height: drawn.height,
      bytes: Uint8List.fromList(drawn.pixels).buffer,
      numChannels: 4,
      order: img.ChannelOrder.bgra,
    );
    drawn.dispose();
    return image;
  }

  /// The pale flat colours of the page itself (the centre's mark behind the
  /// exercise), seen in the empty part right of the pictures ([from]).
  static Future<List<img.Color>> _paperOf(PdfPage page, double from) async {
    final width = (page.width - from).round();
    if (width < 8) return const [];
    final drawn = await page.render(
      x: from.round(),
      width: width,
      height: page.height.round(),
      fullWidth: page.width,
      fullHeight: page.height,
      backgroundColor: 0xffffffff,
    );
    return drawn == null ? const [] : flatColours(_image(drawn));
  }

  /// Pale colours that fill at least 0.3% of [image] each, the biggest
  /// first; nearly equal ones count once.
  static List<img.Color> flatColours(img.Image image) {
    final count = <int, int>{};
    for (final p in image) {
      if (p.r < 150 || p.g < 150 || p.b < 150) continue;
      final key = p.r.toInt() << 16 | p.g.toInt() << 8 | p.b.toInt();
      count[key] = (count[key] ?? 0) + 1;
    }
    final least = image.width * image.height * 0.003;
    final out = <img.Color>[];
    final common = count.entries.where((e) => e.value >= least).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final MapEntry(:key) in common) {
      final c = img.ColorRgb8(key >> 16, key >> 8 & 0xff, key & 0xff);
      if (!out.any((o) => _between(c, o, o, 12))) out.add(c);
    }
    return out;
  }

  /// [c] is [a], [b] or a mix of the two, up to [away] steps off.
  static bool _between(img.Color c, img.Color a, img.Color b, num away) {
    final dr = b.r - a.r, dg = b.g - a.g, db = b.b - a.b;
    final length = dr * dr + dg * dg + db * db;
    final t = length == 0
        ? 0.0
        : (((c.r - a.r) * dr + (c.g - a.g) * dg + (c.b - a.b) * db) / length)
            .clamp(0.0, 1.0);
    return (a.r + dr * t - c.r).abs() <= away &&
        (a.g + dg * t - c.g).abs() <= away &&
        (a.b + db * t - c.b).abs() <= away;
  }

  /// [drawn] without the white paper around the picture, or null when there
  /// is no picture. Only the biggest drawn part counts: a printed number or
  /// a stroke of the next line in the corner is not the picture.
  /// [paper] are more colours to take as paper.
  static img.Image? trim(img.Image drawn, {List<img.Color> paper = const []}) {
    final colours = [img.ColorRgb8(255, 255, 255), ...paper];
    // Where two of the page's colours meet, the pixels are a mix of both.
    bool isPaper(img.Pixel p) {
      if (p.r >= 244 && p.g >= 244 && p.b >= 244) return true;
      if (paper.isEmpty) return false;
      for (var i = 0; i < colours.length; i++) {
        for (var k = i; k < colours.length; k++) {
          if (_between(p, colours[i], colours[k], 10)) return true;
        }
      }
      return false;
    }
    const cell = 4;
    final cols = drawn.width ~/ cell, rows = drawn.height ~/ cell;
    if (cols == 0 || rows == 0) return null;
    // A cell counts when a quarter of it is drawn on.
    final drawnOn = List<int>.filled(cols * rows, 0);
    for (var y = 0; y < rows * cell; y++) {
      for (var x = 0; x < cols * cell; x++) {
        if (!isPaper(drawn.getPixel(x, y))) {
          drawnOn[(y ~/ cell) * cols + x ~/ cell]++;
        }
      }
    }
    final ink = [for (final n in drawnOn) n >= cell * cell / 4];
    // Parts of the picture up to 3 cells apart belong together.
    const near = 3;
    final parts =
        <({int area, int left, int top, int right, int bottom})>[];
    final seen = List<bool>.filled(ink.length, false);
    for (var start = 0; start < ink.length; start++) {
      if (!ink[start] || seen[start]) continue;
      var left = cols, top = rows, right = 0, bottom = 0;
      final todo = [start];
      seen[start] = true;
      while (todo.isNotEmpty) {
        final at = todo.removeLast();
        final x = at % cols, y = at ~/ cols;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
        for (var dy = -near; dy <= near; dy++) {
          for (var dx = -near; dx <= near; dx++) {
            final nx = x + dx, ny = y + dy;
            if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) continue;
            final next = ny * cols + nx;
            if (!ink[next] || seen[next]) continue;
            seen[next] = true;
            todo.add(next);
          }
        }
      }
      final area = (right - left + 1) * (bottom - top + 1);
      parts.add(
          (area: area, left: left, top: top, right: right, bottom: bottom));
    }
    if (parts.isEmpty) return null;
    var best = parts.reduce((a, b) => b.area > a.area ? b : a);
    // Smaller than about 25 × 25 points: a mark, not a picture.
    if (best.area * cell * cell < 25 * 25 * scale * scale) return null;
    // A white wall can split a photo: a tall part beside the biggest one, no
    // higher or lower than it, is the same photo.
    final main = best;
    for (final p in parts) {
      if (p.top < main.top - 2 ||
          p.bottom > main.bottom + 2 ||
          (p.bottom - p.top) * 5 < (main.bottom - main.top) * 2) {
        continue;
      }
      best = (
        area: best.area,
        left: math.min(best.left, p.left),
        top: math.min(best.top, p.top),
        right: math.max(best.right, p.right),
        bottom: math.max(best.bottom, p.bottom),
      );
    }
    return img.copyCrop(
      drawn,
      x: best.left * cell,
      y: best.top * cell,
      width: (best.right - best.left + 1) * cell,
      height: (best.bottom - best.top + 1) * cell,
    );
  }
}
