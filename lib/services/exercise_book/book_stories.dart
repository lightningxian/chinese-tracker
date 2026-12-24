import 'dart:math' as math;

import 'book_forms.dart';
import 'book_page.dart';
import 'book_rows.dart';

/// Bacaan pendek: one story a page, its a/b/c questions in two columns, and
/// sometimes a small extra task (造词, 连一连 …) that is not read.
RawBookSheet? readStoryPage(BookPage page, List<BookGlyph> glyphs) {
  // Only the left half: the right column's lines stand a little higher or
  // lower than those beside them.
  final rows = BookRows.of(page.number,
      glyphs.where((g) => g.right < page.width * 0.42));
  final first = rows.indexWhere((r) =>
      r.left < page.width * 0.2 && bookNumber(r.glyphs)?.number == 1);
  if (first < 0) return null;

  // The right column may start a little higher than the left one.
  final zoneTop = rows[first].top - 13;
  final top = BookRows.of(
      page.number, glyphs.where((g) => g.middleY < zoneTop));
  var zone = [for (final g in glyphs) if (g.middleY >= zoneTop) g];
  if (top.isEmpty) return null;

  // The title is the first line, in the middle; paragraphs follow.
  final sheet = RawBookSheet('', title: top.first.text);
  final story = _paragraphs(page, top.skip(1).toList());

  // An instruction in Indonesian runs across both columns.
  final across = {
    for (final r in BookRows.of(page.number, zone))
      if (r.left < 100 && _isLatinLine(r)) ...r.glyphs,
  };
  final split = _gutter(page, zone);
  zone = [for (final g in zone) if (!across.contains(g)) g];
  for (final side in [
    zone.where((g) => g.left < split),
    zone.where((g) => g.left >= split),
  ]) {
    _readColumn(sheet, BookRows.of(page.number, side), story);
  }
  sheet.extraTask = across.isNotEmpty ||
      BookRows.of(page.number, zone).any(_isExtraTask);
  sheet.questions.sort((a, b) => a.number.compareTo(b.number));
  return sheet;
}

String _paragraphs(BookPage page, List<BookRow> rows) {
  final edge = rows.fold(page.width - 45, (m, r) => math.max(m, r.right));
  final out = StringBuffer();
  for (final (i, r) in rows.indexed) {
    // A finished sentence ends its paragraph when the next word would still
    // have fitted on the line, or when somebody else starts to speak.
    if (i > 0 &&
        _sentenceEnd.hasMatch(rows[i - 1].text) &&
        (_end(rows[i - 1]) + _firstWord(r) <= edge ||
            _speaker.hasMatch(r.text))) {
      out.write('\n');
    }
    out.write(r.text);
  }
  return '$out';
}

final _sentenceEnd = RegExp(r'(?:[。！？!?.…”"]|[。！？]“)\s*$');
final _speaker = RegExp(r'^[\u4e00-\u9fff]{1,6}[^，。“]{0,8}[：:]\s*[“"]');
final _closing = RegExp(r'^[，。、！？；：,.!?;:）)”’》…]$');

/// Where the next character would start: a closing mark takes a whole place.
double _end(BookRow row) {
  final last = row.glyphs.last;
  return _closing.hasMatch(last.text)
      ? math.max(last.right, last.left + last.height.clamp(0, 6) + 9)
      : last.right;
}

/// The width of what cannot be parted from the start of the line: a
/// character with the marks after it, or a Latin word with its brackets.
double _firstWord(BookRow row) {
  final glyphs = row.glyphs;
  var end = 0;
  while (end + 1 < glyphs.length) {
    final here = glyphs[end].text, next = glyphs[end + 1].text;
    final joined = _closing.hasMatch(next) ||
        RegExp(r'^[“‘《（(]$').hasMatch(here) ||
        !RegExp(r'[\u4e00-\u9fff]').hasMatch('$here$next') &&
            !_closing.hasMatch(here);
    if (!joined) break;
    end++;
  }
  return glyphs[end].right - glyphs.first.left;
}

/// The empty strip between the two columns of questions.
double _gutter(BookPage page, List<BookGlyph> zone) {
  final rows = BookRows.of(page.number, zone);
  // Lines of an extra task may run across; only the question lines count.
  final stop = rows.indexWhere((r) => _isExtraTask(r) && r.left < 100);
  final bottom = stop < 0 ? double.infinity : rows[stop].top;
  final ink = [
    for (final g in zone)
      if (g.middleY < bottom && g.text.trim().isNotEmpty) g,
  ];
  var best = page.width / 2;
  var bestCross = 1 << 30;
  var bestRoom = 0.0;
  for (var x = page.width * 0.36; x <= page.width * 0.66; x += 1.5) {
    var cross = 0;
    var before = 0.0;
    var after = page.width;
    for (final g in ink) {
      if (g.left < x && g.right > x) cross++;
      if (g.right <= x) before = math.max(before, g.right);
      if (g.left >= x) after = math.min(after, g.left);
    }
    final room = after - before;
    if (cross < bestCross || cross == bestCross && room > bestRoom) {
      best = (before + after) / 2;
      bestCross = cross;
      bestRoom = room;
    }
  }
  return best;
}

final _tasks = RegExp(r'^(造词|圈一圈|连一连|填词|选词|组词)');

bool _isExtraTask(BookRow r) =>
    _tasks.hasMatch(r.text) ||
    RegExp(r'^\d+\)').hasMatch(r.compact) ||
    // The headings of a table to fill in: Han Zi, Pin Yin.
    r.compact.contains('PINYIN') ||
    _isLatinLine(r);

bool _isLatinLine(BookRow r) =>
    !r.hasHanzi && RegExp(r'[A-Z]{12}').hasMatch(r.compact);

void _readColumn(RawBookSheet sheet, List<BookRow> rows, String story) {
  final found = <RawBookQuestion>[];
  for (final row in rows) {
    if (_isExtraTask(row)) break;
    final numbered = bookNumber(row.glyphs);
    if (numbered != null) {
      found.add(RawBookQuestion(numbered.number, row.page)
        ..story = story
        ..text = BookRows.textOf(numbered.rest));
      continue;
    }
    if (found.isEmpty) {
      sheet.unread.add(row);
      continue;
    }
    final q = found.last;
    final next = String.fromCharCode(97 + q.options.length);
    final choice = _choice(row.glyphs, next);
    if (choice != null) {
      q.options = [...q.options, choice];
    } else if (q.options.isEmpty) {
      q.text += row.text;
    } else {
      q.options = [
        ...q.options.take(q.options.length - 1),
        '${q.options.last}${row.text}',
      ];
    }
  }
  for (final q in found) {
    // A fill-in or connecting task printed among the questions.
    if (q.options.length < 2) {
      sheet.leftOut.add(q.number);
    } else {
      sheet.questions.add(q);
    }
  }
}

/// `a. 扫地` / `a 扫地`: the words after the letter, or null.
String? _choice(List<BookGlyph> glyphs, String letter) {
  if (glyphs.length < 2 || glyphs.first.text != letter) return null;
  final after = glyphs[1];
  if ('.．、'.contains(after.text)) return BookRows.textOf(glyphs.skip(2));
  if (after.left - glyphs.first.right > 3) {
    return BookRows.textOf(glyphs.skip(1));
  }
  return null;
}
