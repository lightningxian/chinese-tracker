import 'book_page.dart';
import 'book_rows.dart';

/// One printed answer: `3. B`, `12. 裤子`, `4. 他们没参加考试。`
class BookKeyEntry {
  const BookKeyEntry(this.block, this.number, this.value);

  /// 0, or 1 for the second set when a key prints its numbers twice (the two
  /// halves of a package both start at 1).
  final int block;
  final int number;
  final String value;

  /// The answer as a choice (`B` → 1), or null when it is not one letter.
  int? get choice {
    final v = value.trim().toUpperCase();
    if (v.length != 1) return null;
    final i = v.codeUnitAt(0) - 65;
    return i >= 0 && i < 8 ? i : null;
  }
}

/// The answers of one package.
class BookKey {
  const BookKey(this.entries);
  final List<BookKeyEntry> entries;

  int get length => entries.length;

  /// This key, then [next], printed further on in the same file: a number that
  /// comes again belongs to the next part.
  BookKey then(BookKey next) => BookKey([
        ...entries,
        for (final e in next.entries)
          BookKeyEntry(
            entries.where((o) => o.number == e.number).length + e.block,
            e.number,
            e.value,
          ),
      ]);

  /// This key with the gaps filled from [other], another copy of it.
  BookKey or(BookKey? other) => BookKey([
        ...entries,
        for (final e in other?.entries ?? const <BookKeyEntry>[])
          if (at(e.number, block: e.block) == null) e,
      ]);

  BookKeyEntry? at(int number, {int block = 0}) {
    for (final e in entries) {
      if (e.number == number && e.block == block) return e;
    }
    return null;
  }
}

/// Reads the key pages (KUNCI JAWABAN …). A page's place tells the answers
/// apart, so two columns that both run 1 to 5 stay two sets.
abstract final class BookKeyReader {
  static final _paket = RegExp(r'^PAKET([A-Z]\d{0,2})$');
  static final _number = RegExp(r'^(\d{1,3})[.．、:：)](.*)$');

  /// The answers in [rows]: package letter → key. [package] is the one named
  /// in the title; a table with a column per package names its own.
  static Map<String, BookKey> read(List<BookRow> rows, String package) {
    final columns = <(double, String)>[];
    final spans = <_Span>[];
    for (final row in rows) {
      for (final piece in row.pieces(9)) {
        final span = _Span(row.middle, piece);
        final paket = _paket.firstMatch(span.compact.toUpperCase());
        if (paket != null) {
          columns.add((span.left, paket.group(1)!));
        } else {
          spans.add(span);
        }
      }
    }
    final numbers = [
      for (final s in spans)
        if (_number.hasMatch(s.compact)) s,
    ];
    // The value stands on the number's line: in the same piece of text, or
    // in the pieces between this number and the next one.
    final cells = <(double, double, int, String)>[];
    for (final n in numbers) {
      final m = _number.firstMatch(n.compact)!;
      var end = double.infinity;
      for (final o in numbers) {
        if (o.left > n.left + 1 &&
            (o.middle - n.middle).abs() <= 9 &&
            o.left < end) {
          end = o.left;
        }
      }
      final rest = [
        for (final s in spans)
          if (!numbers.contains(s) &&
              (s.middle - n.middle).abs() <= 9 &&
              s.left > n.left &&
              s.left < end)
            s,
      ]..sort((a, b) => a.left.compareTo(b.left));
      final value = '${m.group(2)!}${rest.map((s) => s.compact).join()}';
      if (value.isEmpty) continue;
      cells.add((n.left, n.middle, int.parse(m.group(1)!), value));
    }
    // Left column first, each from top to bottom.
    cells.sort((a, b) =>
        (a.$1 - b.$1).abs() > 25 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));

    final out = <String, List<BookKeyEntry>>{};
    for (final c in cells) {
      var owner = package;
      for (final column in columns) {
        if (column.$1 <= c.$1 + 25) owner = column.$2;
      }
      final entries = out.putIfAbsent(owner, () => []);
      final block = entries.where((e) => e.number == c.$3).length;
      entries.add(BookKeyEntry(block, c.$3, c.$4));
    }
    return {for (final e in out.entries) e.key: BookKey(e.value)};
  }
}

class _Span {
  _Span(this.middle, List<BookGlyph> glyphs)
      : left = glyphs.first.left,
        compact = glyphs.map((g) => g.text).join();

  final double middle;
  final double left;
  final String compact;
}
