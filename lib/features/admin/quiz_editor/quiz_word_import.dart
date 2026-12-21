import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../../services/quiz_admin_service.dart';

/// Reading a word list for the Quiz editor (owner 2026-12-21): the centre's
/// Word files ("爱 = ài → Cinta; Suka", one word per line), the same lines
/// pasted as text, or a spreadsheet copy (tab between Chinese, pinyin,
/// Indonesian and, optionally, English).
class QuizWordImport {
  const QuizWordImport(this.words, this.skipped);

  final List<QuizWord> words;

  /// Lines that were not a word (a title, an empty cell, a typo).
  final List<String> skipped;

  static final _line = RegExp(r'^\s*(\S+?)\s*=\s*(.+?)\s*(?:→|->)\s*(.+?)\s*$');
  static final _hanzi = RegExp(r'[\u3400-\u9fff\uf900-\ufaff]');

  /// Pinyin as a key: lower case, letters only (tones kept).
  static String _key(String p) => p.toLowerCase().replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');

  /// Reads [text]; the same word with the same pinyin twice becomes one word
  /// with both meanings, as in the built-in lists.
  static QuizWordImport parse(String text) {
    final words = <QuizWord>[];
    final byKey = <String, int>{};
    final skipped = <String>[];
    for (final raw in const LineSplitter().convert(text)) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      QuizWord? word;
      final m = _line.firstMatch(line);
      if (m != null) {
        word = QuizWord(s: m.group(1)!, p: m.group(2)!, i: splitMeanings(m.group(3)!));
      } else if (line.contains('\t')) {
        final cells = line.split('\t').map((c) => c.trim()).toList();
        if (cells.length >= 3) {
          word = QuizWord(
            s: cells[0],
            p: cells[1],
            i: splitMeanings(cells[2]),
            m: cells.length > 3 && cells[3].isNotEmpty ? splitMeanings(cells[3]) : null,
          );
        }
      }
      if (word == null || !_hanzi.hasMatch(word.s) || word.p.isEmpty || word.i.isEmpty) {
        skipped.add(line);
        continue;
      }
      final key = '${word.s}|${_key(word.p)}';
      final at = byKey[key];
      if (at != null) {
        final old = words[at];
        words[at] = QuizWord(
          s: old.s,
          p: old.p,
          i: [...old.i, ...word.i.where((x) => !old.i.contains(x))],
          m: old.m ?? word.m,
        );
        continue;
      }
      byKey[key] = words.length;
      words.add(word);
    }
    return QuizWordImport(words, skipped);
  }

  /// The text of a Word file (.docx): one line per paragraph and per table
  /// row (cells joined by a tab). Null when the file is not a Word file.
  static String? docxText(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final entry = archive.findFile('word/document.xml');
      if (entry == null) return null;
      final doc = XmlDocument.parse(utf8.decode(entry.content as List<int>));
      final lines = <String>[];
      String textOf(XmlElement e) =>
          e.findAllElements('w:t').map((t) => t.innerText).join();
      void walk(XmlElement e) {
        for (final child in e.childElements) {
          if (child.name.qualified == 'w:tbl') {
            for (final row in child.findAllElements('w:tr')) {
              lines.add(row.findAllElements('w:tc').map(textOf).join('\t'));
            }
          } else if (child.name.qualified == 'w:p') {
            lines.add(textOf(child));
          } else {
            walk(child);
          }
        }
      }

      walk(doc.rootElement);
      return lines.join('\n');
    } catch (_) {
      return null;
    }
  }
}
