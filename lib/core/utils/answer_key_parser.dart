/// Reads an answer key the admin types or pastes for a worksheet, e.g.
///
/// ```
/// 1 D 2 A 3. C
/// 11 √ 12 × 13 ✓
/// 41-45 ECBAD
/// ```
///
/// Each entry maps a question number (1-based, in sheet order) to the index
/// of the right choice: `A` → 0 … `F` → 5; `√` / `对` / `TRUE` → 0 and
/// `×` / `错` / `FALSE` → 1 (true/false questions store 对 first; a single
/// `T` or `F` is not read as true/false because `F` is also a choice). A range
/// (`41-45 ECBAD`) spreads the letters over the numbers. Later entries
/// overwrite earlier ones.
abstract final class AnswerKeyParser {
  static const _trueMarks = {'√', '✓', '✔', '对', 'TRUE', 'BENAR'};
  static const _falseMarks = {'×', '✗', '✘', 'X', '错', 'FALSE', 'SALAH'};

  static final _range = RegExp(
    r'(\d{1,3})\s*[-–~到]\s*(\d{1,3})\s*[.．、:：)]?\s*([A-Fa-f√✓✔×✗✘xX对错]{2,})',
  );
  static final _pair = RegExp(
    r'(\d{1,3})\s*[.．、:：)]?\s*(TRUE|FALSE|BENAR|SALAH|[A-Fa-f]|[√✓✔×✗✘xX对错])(?![A-Za-z])',
    caseSensitive: false,
  );

  /// Question number → correct index. Empty when nothing was readable.
  static Map<int, int> parse(String text) {
    final out = <int, int>{};
    var rest = text;
    for (final m in _range.allMatches(text)) {
      final from = int.parse(m.group(1)!);
      final to = int.parse(m.group(2)!);
      final marks = m.group(3)!;
      if (to < from || to - from + 1 != marks.length) continue;
      for (var i = 0; i < marks.length; i++) {
        final index = _indexOf(marks[i]);
        if (index != null) out[from + i] = index;
      }
      rest = rest.replaceFirst(m.group(0)!, ' ');
    }
    for (final m in _pair.allMatches(rest)) {
      final index = _indexOf(m.group(2)!);
      if (index != null) out[int.parse(m.group(1)!)] = index;
    }
    return out;
  }

  static final _blanksLine = RegExp(
    r'^\s*(\d{1,3})\s*[.．、:：)]?\s*([^\n]*[|｜][^\n]*)$',
    multiLine: true,
  );

  static final _written = RegExp(
    r'(\d{1,3})\s*[.．、:：)]?\s*([一-鿿][^\d\n]*)',
  );

  /// Written answers (Build 1B): `71 书被妹妹拿走了` (the sentence of a
  /// word-order question) or `76 长` (the character for a pinyin gap).
  /// Question number → text, punctuation and spaces kept as typed; a lone
  /// 对 / 错 stays a true/false mark for [parse].
  static Map<int, String> parseWritten(String text) {
    final out = <int, String>{};
    // Fill in the blanks (`56 两点 | 3点`): the whole line, digits too.
    var rest = text;
    for (final m in _blanksLine.allMatches(text)) {
      out[int.parse(m.group(1)!)] = m.group(2)!.trim();
      rest = rest.replaceFirst(m.group(0)!, '');
    }
    for (final m in _written.allMatches(rest)) {
      final value = m.group(2)!.trim();
      if (value.isEmpty || value == '对' || value == '错') continue;
      out[int.parse(m.group(1)!)] = value;
    }
    return out;
  }

  /// The words of a word-order question put into the order of [sentence];
  /// null when the words do not make up the sentence (punctuation and
  /// spaces are ignored). Longer words are tried first, so `一条` wins over
  /// `一`.
  static List<String>? orderSegments(List<String> segments, String sentence) {
    final strip = RegExp(r'[\s。，,.!?！？、；;：:“”"‘’]');
    final target = sentence.replaceAll(strip, '');
    final pool = [
      for (final s in segments)
        if (s.replaceAll(strip, '').isNotEmpty) s,
    ];
    // Longest first, and one step back when a choice leads nowhere: 会 and
    // 会跳舞 may both fit where only one of them ends in the sentence.
    pool.sort((a, b) =>
        b.replaceAll(strip, '').length.compareTo(a.replaceAll(strip, '').length));
    final bare = [for (final s in pool) s.replaceAll(strip, '')];
    if (bare.fold<int>(0, (n, s) => n + s.length) != target.length) return null;
    final used = List.filled(pool.length, false);
    final out = <String>[];
    bool place(int pos) {
      if (pos == target.length) return true;
      final tried = <String>{};
      for (var i = 0; i < pool.length; i++) {
        if (used[i] || !target.startsWith(bare[i], pos) || !tried.add(bare[i])) {
          continue;
        }
        used[i] = true;
        out.add(pool[i]);
        if (place(pos + bare[i].length)) return true;
        out.removeLast();
        used[i] = false;
      }
      return false;
    }

    return place(0) ? out : null;
  }

  /// The key of a word-order question: [value] is the sentence, or several
  /// right ones with ` / ` between (`明天我去北京 / 我明天去北京`). Null when a
  /// sentence does not use exactly [segments].
  static WordOrderKey? wordOrder(List<String> segments, String value) {
    final sentences = [
      for (final s in value.split(RegExp(r'\s*[/／]\s*')))
        if (s.trim().isNotEmpty) s.trim(),
    ];
    if (sentences.isEmpty) return null;
    final order = orderSegments(segments, sentences.first);
    if (order == null) return null;
    final also = <String>[];
    final seen = {bareSentence(order.join())};
    for (final s in sentences.skip(1)) {
      if (orderSegments(segments, s) == null) return null;
      if (seen.add(bareSentence(s))) also.add(s);
    }
    return WordOrderKey(order, also);
  }

  /// A sentence as word orders are compared: no spaces, no punctuation (as
  /// `sentenceKey` in functions/exercise_play.js).
  static String bareSentence(String text) =>
      text.replaceAll(RegExp(r'[\s\p{P}]', unicode: true), '');

  static int? _indexOf(String mark) {
    final upper = mark.toUpperCase();
    if (upper.length == 1 &&
        upper.codeUnitAt(0) >= 65 &&
        upper.codeUnitAt(0) <= 70) {
      return upper.codeUnitAt(0) - 65;
    }
    if (_trueMarks.contains(mark) || _trueMarks.contains(upper)) return 0;
    if (_falseMarks.contains(mark) || _falseMarks.contains(upper)) return 1;
    return null;
  }
}

/// A word-order key ([AnswerKeyParser.wordOrder]).
class WordOrderKey {
  const WordOrderKey(this.order, this.also);

  /// The question's parts in the right order.
  final List<String> order;

  /// Other fully right sentences, without repeats of [order].
  final List<String> also;
}
