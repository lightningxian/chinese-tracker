part of 'question_import_utils.dart';

/// One numbered question as found in the page texts.
class _HskRawItem {
  _HskRawItem(this.number, this.page, {this.unsure = false, this.group})
      : lastPage = page;

  final int number;
  final int page;
  final bool unsure;

  /// The `80-81.` group whose passage it shares (owner 2026-12-02: the
  /// passage goes on every question of the group).
  final _HskGroup? group;

  /// Page of the last line added (a line after its choices on the same
  /// page continues the last choice).
  int lastPage;

  /// Text lines of the question (passage, sentence, ★ line), spaces kept.
  final List<String> lines = [];

  /// HSK 1-2: the pinyin line printed above each of [lines] ('' = none).
  final List<String> linePinyin = [];

  /// Lines carrying its own lettered choices.
  final List<String> optionLines = [];
  final List<String> optionPinyin = [];

  /// Pinyin printed above a character gap.
  String pinyin = '';

  void addLine(String line, String pinyin, int page) {
    lines.add(line);
    linePinyin.add(pinyin);
    lastPage = page;
  }

  void addOption(String line, String pinyin, int page) {
    optionLines.add(line);
    optionPinyin.add(pinyin);
    lastPage = page;
  }
}

/// A `80-81.` / `71-75.` group inside a block: one passage for several
/// questions (HSK 4-6), sometimes with choices shared by the group (HSK 6
/// 71-80: sentences A-E for the gaps (71)…(75)).
class _HskGroup {
  _HskGroup(this.start, this.end);

  final int start;
  final int end;
  final List<String> passage = [];
  final List<String> passagePinyin = [];
  final List<String> optionLines = [];
  final List<String> optionPinyin = [];
}

/// A `第 a-b 题` block of the paper.
class _HskRange {
  _HskRange(this.start, this.end, this.section, this.page,
      {this.kind, this.instruction = ''});

  final int start;
  final int end;
  final String section;
  final int page;

  /// The instruction printed after the heading (`看图，用词造句。`).
  final String instruction;

  /// Last page of the block (the page before the next block starts).
  int lastPage = 0;

  /// Standard Course: the form every question of the block has, read from
  /// the block's instruction (`连词成句` → word order); null = decide per
  /// question as on an HSK paper.
  final String? kind;

  /// Lettered choices shared by the block (sentences A–F, word bank).
  final List<String> sharedOptionLines = [];
  final List<String> sharedPinyin = [];
  final List<_HskRawItem> items = [];
  final List<_HskGroup> groups = [];

  /// Lines before the first question that are not choices (HSK 6 101: the
  /// numbered rules of the summary).
  final List<String> intro = [];

  /// Text pages left over before the heading (HSK 6 101: the article to
  /// summarise is printed before its instruction page).
  final List<String> leadText = [];
  int expected = 0;

  void addShared(String line, String pinyin) {
    sharedOptionLines.add(line);
    sharedPinyin.add(pinyin);
  }
}

/// What the level's paper format fixes for a question (owner report
/// 2026-12-02): its form, and its pictures (0 none, n per question in the
/// order printed, -1 the block's shared pictures A-F).
class _HskTemplate {
  const _HskTemplate(this.form,
      {this.pictures = 0, this.examples = 0, this.wordSpaces = false});

  final String form;
  final int pictures;

  /// Pictures of the block's example, printed before the questions'.
  final int examples;

  /// HSK 6 61-70: each choice is a set of words; keep the spaces.
  final bool wordSpaces;
}

/// Builds the parts and questions of a whole HSK paper from the text of its
/// pages (docs/PLAN.md, Build 1B, Must 3). The reader's numbers are not
/// trusted blindly: inside a `第 a-b 题` block every numbered line takes the
/// next number of the block when its printed digits do not fit (an OCR
/// `S1.` for `51.`), and every number the level's format expects gets a
/// slot even when no line was read for it.
class _HskPaperParser {
  _HskPaperParser(List<String> pages, {this.fileName = ''})
      : standardCourse = _isStandardCourse(pages),
        pages = [
          // The reader marks a wide gap between two columns with a tab; a
          // Standard Course workbook splits two questions printed on one
          // line. An HSK paper keeps its tabs (pinyin above each choice)
          // and reads two-column pages column by column.
          for (final p in pages)
            _isStandardCourse(pages)
                ? p
                    .replaceAll(RegExp(r'\t(?=\s*\d{1,2}\s*[\.．、])'), '\n')
                    .replaceAll('\t', ' ')
                : _unfoldColumns(p),
        ],
        rawPages = pages;

  final List<String> pages;

  /// The page texts as read (tabs kept), for the textbook columns.
  final List<String> rawPages;

  /// Owner 2026-11-25: a lesson of HSK Standard Course (标准教程), textbook
  /// pages and workbook pages, instead of an HSK paper.
  final bool standardCourse;
  final String fileName;

  static final _scMark = RegExp(r'标\s*准\s*教\s*程|Standard\s+Course');
  static bool _isStandardCourse(List<String> pages) =>
      pages.any((p) => _scMark.hasMatch(p));

  static final _range = RegExp(r'第\s*(\d{1,2})\s*[-–—~～]\s*(\d{1,2})\s*题');
  static final _skillHeading =
      RegExp(r'^\s*([一二三四五])\s*[、，,.．]?\s*(听\s*力|阅\s*读|书\s*写|复\s*习)');
  // Standard Course: the instruction after `第 1-5 题：`, and lines that
  // are only the page header or the English instruction.
  static final _rangeLead = RegExp(r'^\s*第\s*(\d{1,2})\s*[-–—~～]\s*(\d{1,2})\s*题\s*[:：]?\s*(.*)$');
  static final _scNoise = RegExp(
      r'标\s*准\s*教\s*程|Standard\s+Course|Workbook|^\s*Q[a-z]*\s*[a-z]*\s*\d|^\s*Qu?e?st?i?o?n',
      caseSensitive: false);
  static final _englishTitle = RegExp(r"^[A-Z][A-Za-z'’ ,!?]{6,}$");
  static final _partHeading = RegExp(r'^\s*第\s*([一二三四五])\s*部\s*分');
  static final _numbered = RegExp(
      r'^\s*[(（]?\s*([0-9OoSsIl|Zz]{1,2})\s*(?:[\.．、，,:：)）]|\s+(?=\S))\s*(.*)$');
  static final _example = RegExp(r'^\s*例\s*如');
  // `A:` / `B:` start the lines of a dialogue, not choices.
  // A letter may carry a quote mark the engine glued to it (`”C`).
  static final _letterToken = RegExp(r'^["“”]?([A-F])[\.．]?$');

  /// What the engine reads for a choice letter on a one-line word bank
  /// (measured on H326202Z, docs/PLAN.md §6).
  static const _letterMisreads = <String, Set<String>>{
    'B': {'8', 'BB'},
    'C': {'CC', '(', 'c'},
    'D': {'DD', 'O'},
    'E': {'王', 'EE', '巳'},
    'F': {'下', 'FF', 'r'},
  };
  // "下面是书写部分", "请在书写考试开始后作答": pages between parts.
  static final _between = RegExp(r'下\s*面\s*是.*部\s*分|请\s*在.*作\s*答');
  // What the engine makes of a printed ★.
  static final _starNoise = RegExp(r'^[★☆*%YK广友让X]\s+');
  static final _pinyinOnly = RegExp(r'^[a-zA-Züāáǎàēéěèīíǐìōóǒòūúǔù]{1,8}$');
  static final _code = RegExp(r'H\s*(\d)\s*(\d{5})\s*([A-Z])');
  static final _levelWord = RegExp(r'HSK\s*[（(]\s*([一二三四五六])\s*级');
  static final _cjk = RegExp(r'[一-鿿]');

  // HSK paper (owner report 2026-12-02): a heading may carry its
  // instruction (`第 11-25题: 请选出正确答案。`), three-digit numbers and a
  // single number (`第 101 题： 缩写。`).
  static final _rangeHead = RegExp(
      r'^[\s|,，.、]*第\s*(\d{1,3})\s*(?:[-–—~～]\s*(\d{1,3})\s*)?题\s*[:：]?\s*(.*)$');
  // `80-81.`, `46-48.`: a passage shared by a group of questions.
  static final _groupHead =
      RegExp(r'^(\d{1,3})\s*[-–—~～]\s*(\d{1,3})\s*[.．。,，]?[\s，,。.、|]*$');
  // A printed number: `12.`, `33.你`, `100. 页`; a bracketed `(72)` is a
  // gap in a passage, never a question on an HSK paper.
  static final _numberedHsk = RegExp(
      r'^\s*([0-9OoSsIl|Zz]{1,3})(?:\s*([\.．、，,:：])|\s+(?=\S))\s*(.*)$');
  static final _numStart = RegExp(r'^\s*(\d{1,3})\s*[.．、]');
  static final _letterStart = RegExp(r'^\s*(?:\d{1,3}\s*[.．、]\s*)?([A-F])(?:\s|$)');
  // Answer boxes printed beside a question.
  static final _boxes = RegExp(r'[□■☐▢◻]');
  static final _speaker = RegExp(r'^(女|男|问|[AB])\s*[:：]');
  static final _latinWord = RegExp(r'[a-zāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü]{2,}');
  static final _latinChar =
      RegExp(r'[A-Za-zāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜüĀÁǍÀĒÉĚÈĪÍǏÌŌÓǑÒŪÚǓÙ]');
  static final _noiseMark = RegExp(r'[A-Za-z0-9|$#%@&*=+<>\[\]\\/?]');

  /// A two-column page (HSK 5-6 listening: `1. A … <tab> 7. A …`, then
  /// `B … <tab> B …`) is read as its left column, then its right one; two
  /// questions on one row (`96. 镜子 <tab> 97. 寄`) become two lines.
  static String _unfoldColumns(String page) {
    final lines = page.split('\n');
    final splits = <(String, String)?>[];
    var columns = 0;
    var letterRows = 0;
    for (final line in lines) {
      (String, String)? split;
      // Stray marks between the columns (`， <tab> 32. A …`) are dropped.
      final parts = [
        for (final p in line.split('\t'))
          if (RegExp(r'[0-9A-Za-z一-鿿]').hasMatch(p)) p,
      ];
      for (var i = 1; i < parts.length && split == null; i++) {
        final left = parts.sublist(0, i).join('\t').trim();
        final right = parts.sublist(i).join('\t').trim();
        if (right.isEmpty) continue;
        final ln = _numStart.firstMatch(left);
        final rn = _numStart.firstMatch(right);
        if (rn != null) {
          final r = int.parse(rn.group(1)!);
          final l = ln == null ? null : int.parse(ln.group(1)!);
          if (l == null && left.isNotEmpty) continue;
          if (l == null || r > l) {
            split = (left, right);
            if (l != null && r >= l + 2) columns++;
          }
          continue;
        }
        final ll = _letterStart.firstMatch(left)?.group(1);
        final rl = _letterStart.firstMatch(right)?.group(1);
        if (rl != null && (ll == rl || left.isEmpty)) {
          split = (left, right);
          letterRows++;
        }
      }
      splits.add(split);
    }
    // A page with one row of numbers (`13. A … <tab> 15. A …`) is two
    // columns too when its choice rows are split the same way.
    if (columns >= 2 || (columns == 1 && letterRows >= 2)) {
      return [
        for (var i = 0; i < lines.length; i++)
          if (splits[i] == null) lines[i] else if (splits[i]!.$1.isNotEmpty) splits[i]!.$1,
        for (final s in splits)
          if (s != null) s.$2,
      ].join('\n');
    }
    return [
      for (var i = 0; i < lines.length; i++)
        if (splits[i] case final s?
            when _numStart.hasMatch(s.$1) && _numStart.hasMatch(s.$2)) ...[
          s.$1,
          s.$2,
        ] else
          lines[i],
    ].join('\n');
  }

  /// HSK 1-2: a pinyin line (Latin with words, hardly any character) above
  /// the Chinese line it reads.
  static bool _isPinyinLine(String line) {
    if (!_latinWord.hasMatch(line)) return false;
    final latin = _latinChar.allMatches(line).length;
    final cjk = _cjk.allMatches(line).length;
    return latin >= 3 && latin >= cjk * 4;
  }

  /// The words of a pinyin line, without the marks the engine adds.
  static String _cleanPinyin(String text) => [
        for (final t in text.split(RegExp(r'\s+')))
          if (_latinChar.hasMatch(t)) t.replaceAll(RegExp(r'[一-鿿＿_]'), ''),
      ].where((t) => t.isNotEmpty).join(' ');

  /// The pinyin of a line split into [count] pieces: by the tabs between
  /// the choices, else word by word; null when they do not match.
  static List<String>? _pinyinParts(String pinyin, int count) {
    if (pinyin.isEmpty || count < 1) return null;
    final byTab = [
      for (final p in pinyin.split('\t'))
        if (_cleanPinyin(p) case final c when c.isNotEmpty) c,
    ];
    if (byTab.length == count) return byTab;
    final words = _cleanPinyin(pinyin).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length == count) return words;
    return null;
  }

  /// HSK 1 31-35: `你们什么时候认识的？ □ B 高小姐。`: the question, and
  /// the choice printed in the right column (null when there is none).
  static (String, String?) _splitRight(String text) {
    final tokens = text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    for (var i = tokens.length - 2; i >= 1; i--) {
      if (_letterToken.firstMatch(tokens[i]) == null) continue;
      final after = tokens.sublist(i + 1);
      if (!after.any(_cjk.hasMatch)) return (text, null);
      if (after.any((t) => _letterToken.hasMatch(t))) return (text, null);
      final left = [...tokens.sublist(0, i)];
      while (left.isNotEmpty &&
          (_letterToken.hasMatch(left.last) ||
              RegExp(r'^[，,。.＿_0O\[\]|]+$').hasMatch(left.last))) {
        left.removeLast();
      }
      if (!left.any(_cjk.hasMatch)) return (text, null);
      return (left.join(' '), tokens.sublist(i).join(' '));
    }
    return (text, null);
  }

  /// What the engine reads for an answer box after a question: a lone
  /// `0`, `O`, `[`.
  static String _stripAnswerBox(String text) => text
      .replaceAll(_boxes, ' ')
      .replaceFirst(RegExp(r'\s+[0O\[\]|]\s*$'), '')
      .trim();

  /// The format of each level the reader knows (HSK 3 keeps the rules
  /// measured on its papers).
  static _HskTemplate? _templateFor(int? level, int n) {
    const tf = HskForm.trueFalse;
    const choice = HskForm.choice;
    const pic = HskForm.picture;
    switch (level) {
      case 1:
        if (n <= 5) return const _HskTemplate(tf, pictures: 1, examples: 2);
        if (n <= 10) return const _HskTemplate(pic, pictures: 3, examples: 3);
        if (n <= 15) return const _HskTemplate(pic, pictures: -1);
        if (n <= 20) return const _HskTemplate(choice);
        if (n <= 25) return const _HskTemplate(tf, pictures: 1, examples: 2);
        if (n <= 30) return const _HskTemplate(pic, pictures: -1);
        if (n <= 35) return const _HskTemplate(HskForm.matching);
        if (n <= 40) return const _HskTemplate(HskForm.wordBank);
      case 2:
        if (n <= 10) return const _HskTemplate(tf, pictures: 1, examples: 2);
        if (n <= 20) return const _HskTemplate(pic, pictures: -1);
        if (n <= 35) return const _HskTemplate(choice);
        if (n <= 40) return const _HskTemplate(pic, pictures: -1);
        if (n <= 45) return const _HskTemplate(HskForm.wordBank);
        if (n <= 50) return const _HskTemplate(tf);
        if (n <= 60) return const _HskTemplate(HskForm.matching);
      case 4:
        if (n <= 10) return const _HskTemplate(tf);
        if (n <= 45) return const _HskTemplate(choice);
        if (n <= 55) return const _HskTemplate(HskForm.wordBank);
        if (n <= 65) return const _HskTemplate(HskForm.reorder);
        if (n <= 85) return const _HskTemplate(choice);
        if (n <= 95) return const _HskTemplate(HskForm.reorder);
        if (n <= 100) {
          return const _HskTemplate(HskForm.sentenceWithWord,
              pictures: 1, examples: 1);
        }
      case 5:
        if (n <= 90) return const _HskTemplate(choice);
        if (n <= 98) return const _HskTemplate(HskForm.reorder);
        if (n == 99) return const _HskTemplate(HskForm.open);
        if (n == 100) return const _HskTemplate(HskForm.open, pictures: 1);
      case 6:
        if (n <= 60) return const _HskTemplate(choice);
        if (n <= 70) return const _HskTemplate(choice, wordSpaces: true);
        if (n <= 80) return const _HskTemplate(HskForm.matching);
        if (n <= 100) return const _HskTemplate(choice);
        if (n == 101) return const _HskTemplate(HskForm.open);
    }
    return null;
  }

  static const _chineseDigits = {
    '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6,
  };

  HskPaperDraft build() {
    final (code, level) = standardCourse ? _courseCodeAndLevel() : _codeAndLevel();
    final ranges = <_HskRange>[];
    var skillHeading = '';
    var partHeading = '';
    _HskRange? current;
    _HskRawItem? item;
    var inExample = false;
    var pendingPinyin = '';

    final hsk = !standardCourse;
    var gapPinyin = '';
    // HSK 1-2 print pinyin above the characters (owner 2026-12-02).
    final lowLevel = hsk && level != null && level <= 2;
    _HskGroup? group;
    // Text lines after a question's last choice on a new page: the start
    // of what comes next (HSK 6 101: the article before its instruction).
    final orphan = <String>[];

    // Standard Course: the review part numbers from 1 again; its numbers
    // follow on after the last one (`四、复习 第1-2题` → 55, 56).
    var maxEnd = 0;
    var offset = 0;
    for (var p = 0; p < pages.length; p++) {
      final pageNo = p + 1;
      pendingPinyin = '';
      for (final rawLine in pages[p].split('\n')) {
        final tabbed = rawLine.trim();
        final line = tabbed.replaceAll('\t', ' ');
        if (line.isEmpty) continue;
        final joined = QuestionImportUtils.joinCjkSpaces(line);
        if (hsk) {
          final head = _rangeHead.firstMatch(joined);
          if (head != null) {
            final a = int.parse(head.group(1)!);
            final b = int.parse(head.group(2) ?? head.group(1)!);
            final again = current != null && current.start == a && current.end == b;
            if (b >= a && !again) {
              final section = [
                if (skillHeading.isNotEmpty) skillHeading,
                if (partHeading.isNotEmpty) partHeading,
                a == b ? '第$a题' : '第$a-$b题',
              ].join(' · ');
              current = _HskRange(a, b, section, pageNo,
                  instruction: QuestionImportUtils.joinCjkSpaces(head.group(3)!.trim()))
                ..expected = a;
              current.leadText.addAll(orphan);
              ranges.add(current);
              item = null;
              group = null;
              inExample = false;
              pendingPinyin = '';
              gapPinyin = '';
            }
            orphan.clear();
            continue;
          }
        }
        if (standardCourse) {
          final lead = _rangeLead.firstMatch(joined);
          if (lead != null) {
            final a = int.parse(lead.group(1)!);
            final b = int.parse(lead.group(2)!);
            if (b >= a) {
              // Numbers that start again below what was read (the review
              // part) follow on after the last one; later blocks of the same
              // part keep that shift (第1-2题 → 55-56, 第3-4题 → 57-58).
              if (a + offset <= maxEnd) offset = maxEnd - a + 1;
              final kind = _kindOf(lead.group(3)!, skillHeading);
              final section = [
                if (skillHeading.isNotEmpty) skillHeading,
                if (partHeading.isNotEmpty) partHeading,
                '第$a-$b题',
              ].join(' · ');
              current = _HskRange(a + offset, b + offset, section, pageNo,
                  kind: kind)
                ..expected = a + offset;
              ranges.add(current);
              if (b + offset > maxEnd) maxEnd = b + offset;
              item = null;
              inExample = false;
              pendingPinyin = '';
            }
            continue;
          }
          final marks = _markers(line);
          if (marks.isEmpty && _scNoise.hasMatch(line)) continue;
        }

        final skill = _skillHeading.firstMatch(joined);
        if (skill != null) {
          skillHeading = '${skill.group(1)}、${skill.group(2)!.replaceAll(' ', '')}';
          partHeading = '';
          continue;
        }
        final part = _partHeading.firstMatch(joined);
        if (part != null && !_range.hasMatch(joined)) {
          partHeading = '第${part.group(1)}部分';
          continue;
        }
        if (hsk) {
          final cur = current;
          if (cur == null) continue; // cover and instruction pages
          final g = _groupHead.firstMatch(line);
          if (g != null) {
            final a = int.parse(g.group(1)!);
            final b = int.parse(g.group(2)!);
            if (b > a && a >= cur.start && b <= cur.end) {
              group = _HskGroup(a, b);
              cur.groups.add(group);
              item = null;
              inExample = false;
              pendingPinyin = '';
              orphan.clear();
              continue;
            }
          }
          if (_between.hasMatch(joined)) {
            item = null;
            continue;
          }
          if (lowLevel && _isPinyinLine(line)) {
            pendingPinyin = tabbed;
            continue;
          }
          final py = pendingPinyin;
          pendingPinyin = '';
          if (_example.hasMatch(joined)) {
            inExample = true;
            // HSK 1 31-35: the example row also prints choice A.
            if (lowLevel) {
              final rest = _stripAnswerBox(line.replaceFirst(RegExp(r'^\s*例\s*如\s*[:：]?'), ''));
              final (_, right) = _splitRight(rest);
              if (right != null) {
                final parts = py.split('\t');
                final rightPy = parts.length >= 2 ? _cleanPinyin(parts.last) : '';
                if (group != null) {
                  group.optionLines.add(right);
                  group.optionPinyin.add(rightPy);
                } else {
                  cur.addShared(right, rightPy);
                }
              }
            }
            continue;
          }
          var text = line.replaceAll(_boxes, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
          // `A为天文学…`: a letter glued to its choice.
          text = text.replaceFirstMapped(
              RegExp(r'^([A-F])(?=[一-鿿“"])'), (m) => '${m.group(1)} ');
          final numbered = _numberedHsk.firstMatch(text);
          final printed = numbered == null ? null : _readNumber(numbered.group(1)!);
          if (printed != null) {
            // A number followed only by a space (`10 分钟就到了`) is a
            // question only where the next one is due.
            final spaced = numbered!.group(2) == null;
            final fits = printed >= cur.expected && printed <= cur.expected + 2;
            final assigned = spaced && !fits ? null : _assign(cur, printed);
            if (assigned != null) {
              inExample = false;
              orphan.clear();
              if (group != null && assigned.$1 > group.end) group = null;
              final it = _HskRawItem(assigned.$1, pageNo,
                  unsure: assigned.$2,
                  group: group != null && assigned.$1 >= group.start ? group : null);
              item = it;
              cur.items.add(it);
              if (gapPinyin.isNotEmpty) {
                it.pinyin = gapPinyin;
                gapPinyin = '';
              }
              var rest = numbered.group(3)!.trim();
              final restMarks = _markers(rest);
              final restIsOptions =
                  restMarks.length >= 2 || (restMarks.isNotEmpty && restMarks.first.$1 == 0);
              if (!restIsOptions) rest = _stripAnswerBox(rest);
              var restPy = py;
              if (lowLevel && !restIsOptions) {
                final (left, right) = _splitRight(rest);
                if (right != null) {
                  final parts = [
                    for (final part in py.split('\t'))
                      if (_cleanPinyin(part).isNotEmpty) part,
                  ];
                  final rightPy = parts.length >= 2 ? _cleanPinyin(parts.last) : '';
                  restPy = parts.length >= 2 ? parts.first : py;
                  if (group != null) {
                    group.optionLines.add(right);
                    group.optionPinyin.add(rightPy);
                  } else {
                    cur.addShared(right, rightPy);
                  }
                  rest = left;
                }
              }
              if (rest.isNotEmpty) {
                if (restIsOptions) {
                  it.addOption(rest, restPy, pageNo);
                } else {
                  it.addLine(rest, restPy, pageNo);
                }
              }
              continue;
            }
          }
          // HSK 3 writing: the pinyin above a character gap ends an
          // example and belongs to the next numbered line.
          if (!lowLevel && !text.contains(' ') && _pinyinOnly.hasMatch(text)) {
            inExample = false;
            gapPinyin = text;
            continue;
          }
          if (inExample) continue;
          final markers = _markers(text);
          final cjkCount = _cjk.allMatches(text).length;
          if (markers.isEmpty &&
              (cjkCount == 0 || RegExp(r'[-~=_]{3,}').hasMatch(text))) {
            continue;
          }
          // Stray marks of a picture page (`3 中`, `司 ? |`).
          if (markers.isEmpty && cjkCount <= 1 && _noiseMark.hasMatch(text)) continue;
          final isOptions =
              markers.length >= 2 || (markers.isNotEmpty && markers.first.$1 == 0);
          final star = text.startsWith('★') || _starNoise.hasMatch(text);
          final grp = group;
          // HSK 4 80-81: the ★ questions of a group carry no number.
          if (grp != null &&
              star &&
              !isOptions &&
              (item == null || item.optionLines.isNotEmpty) &&
              cur.expected <= grp.end) {
            final assigned = _assign(cur, cur.expected)!;
            final it = _HskRawItem(assigned.$1, pageNo, unsure: assigned.$2, group: grp);
            item = it;
            cur.items.add(it);
            it.addLine(text, py, pageNo);
            continue;
          }
          final it = item;
          if (it == null) {
            if (isOptions) {
              if (grp != null) {
                grp.optionLines.add(text);
                grp.optionPinyin.add(py);
              } else {
                cur.addShared(text, py);
              }
            } else if (grp != null) {
              grp.passage.add(text);
              grp.passagePinyin.add(py);
            } else {
              cur.intro.add(text);
            }
            continue;
          }
          if (it.optionLines.isNotEmpty && !isOptions) {
            // A choice printed on two lines (HSK 6 51-60), or what starts
            // the next part of the paper on a new page.
            if (pageNo == it.lastPage) {
              it.optionLines[it.optionLines.length - 1] += ' $text';
            } else {
              orphan.add(text);
            }
            continue;
          }
          if (isOptions) {
            it.addOption(text, py, pageNo);
          } else {
            it.addLine(text, py, pageNo);
          }
          continue;
        }
        final range = _range.firstMatch(joined);
        if (range != null && joined.length <= 16) {
          final a = int.parse(range.group(1)!);
          final b = int.parse(range.group(2)!);
          if (b >= a) {
            final section = [
              if (skillHeading.isNotEmpty) skillHeading,
              if (partHeading.isNotEmpty) partHeading,
              '第$a-$b题',
            ].join(' · ');
            current = _HskRange(a, b, section, pageNo)..expected = a;
            ranges.add(current);
            item = null;
            inExample = false;
            pendingPinyin = '';
          }
          continue;
        }
        if (current == null) continue; // cover and instruction pages
        if (_between.hasMatch(joined)) {
          item = null;
          continue;
        }
        if (_example.hasMatch(joined)) {
          inExample = true;
          pendingPinyin = '';
          continue;
        }

        final numbered = _numbered.firstMatch(line);
        final read = numbered == null ? null : _readNumber(numbered.group(1)!);
        final number = read == null ? null : read + offset;
        if (number != null) {
          final assigned = _assign(current, number, anyOrder: standardCourse);
          if (assigned != null) {
            inExample = false;
            item = _HskRawItem(assigned.$1, pageNo, unsure: assigned.$2);
            if (pendingPinyin.isNotEmpty) {
              item.pinyin = pendingPinyin;
              pendingPinyin = '';
            }
            current.items.add(item);
            final rest = numbered!.group(2)!.trim();
            if (rest.isNotEmpty) {
              if (_markers(rest).length >= 2) {
                item.optionLines.add(rest);
              } else {
                item.lines.add(rest);
              }
            }
            continue;
          }
        }
        final tokens = line.split(RegExp(r'\s+'));
        if (tokens.length == 1 && _pinyinOnly.hasMatch(tokens.single)) {
          // The pinyin above a gap ends an example and belongs to the next
          // numbered line.
          inExample = false;
          pendingPinyin = tokens.single;
          continue;
        }
        if (inExample) continue;
        final markers = _markers(line);
        // Answer-sheet rules, page codes, stray marks: no Chinese, or rule
        // marks (the last line of a passage can be a single `了。`).
        if (markers.isEmpty &&
            (!_cjk.hasMatch(line) || RegExp(r'[-~=_]{3,}').hasMatch(line))) {
          continue;
        }
        final isOptions = markers.length >= 2 ||
            (markers.isNotEmpty && markers.first.$1 == 0);
        if (item == null) {
          if (isOptions) current.sharedOptionLines.add(line);
          continue;
        }
        if (isOptions) {
          item.optionLines.add(line);
        } else {
          item.lines.add(line);
        }
      }
    }

    final draft = _toDraft(code, level, ranges);
    if (!standardCourse) return draft;
    // A bracket the engine read twice (`（ ））`).
    for (final slot in draft.slots) {
      slot.prompt = slot.prompt.replaceAll(RegExp(r'（ ）\s*[)）]'), '（ ）');
    }
    final firstRangePage = ranges.isEmpty ? pages.length + 1 : ranges.first.page;
    draft
      ..standardCourse = true
      ..title = [
        'Standard Course${level == null ? '' : ' $level'}',
        if (_lessonTitle() case final t?) t,
      ].join(' · ')
      ..context = StandardCourseText.fromPages(
          [for (var i = 0; i < firstRangePage - 1 && i < rawPages.length; i++) rawPages[i]]);
    return draft;
  }

  /// The form of a Standard Course block from its instruction.
  static String? _kindOf(String instruction, String skillHeading) {
    final t = instruction.replaceAll(RegExp(r'\s'), '');
    if (t.contains('图片') && skillHeading.contains('听')) return HskForm.picture;
    if (t.contains('判断对错')) return HskForm.trueFalse;
    if (t.contains('问答') || t.contains('配对')) return HskForm.matching;
    if (t.contains('连词成句')) return HskForm.reorder;
    if (t.contains('看拼音')) return HskForm.pinyinChar;
    if (t.contains('辨认汉字')) return HskForm.charPair;
    if (t.contains('课文') || skillHeading.contains('复习')) {
      return HskForm.fillBlanks;
    }
    if (t.contains('组词')) return HskForm.open;
    if (t.contains('词语填空') || t.contains('选词填空')) return HskForm.wordBank;
    if (t.contains('选择正确答案')) return HskForm.choice;
    return null;
  }

  /// `标准教程 3` → level 3; the code from the file name's lesson number
  /// (`Bab 1.pdf` → `SC3-01`), else empty (the file name is used).
  (String, int?) _courseCodeAndLevel() {
    int? level;
    for (final page in pages) {
      final m = RegExp(r'标\s*准\s*教\s*程\s*(\d)|Standard\s+Course\s*(\d)')
          .firstMatch(page);
      if (m != null) {
        level = int.tryParse(m.group(1) ?? m.group(2)!);
        break;
      }
    }
    if (level != null && (level < 1 || level > 6)) level = null;
    final lesson = RegExp(r'(\d{1,2})').firstMatch(fileName.split('/').last);
    final code = level == null || lesson == null
        ? ''
        : 'SC$level-${lesson.group(1)!.padLeft(2, '0')}';
    return (code, level);
  }

  /// The lesson's Chinese title: the line printed above its English title
  /// (`周末你有什么打算` above `What's your plan for the weekend`).
  String? _lessonTitle() {
    for (final page in pages) {
      final lines = page.split('\n').map((l) => l.trim()).toList();
      for (var i = 1; i < lines.length; i++) {
        if (!_englishTitle.hasMatch(lines[i])) continue;
        final prev = QuestionImportUtils.joinCjkSpaces(lines[i - 1]);
        if (RegExp(r'^[一-鿿]{3,16}$').hasMatch(prev)) return prev;
      }
    }
    return null;
  }

  /// Digits of a printed number, with the engine's usual misreads.
  static int? _readNumber(String token) {
    if (!token.contains(RegExp(r'\d'))) return null;
    final fixed = token
        .replaceAll(RegExp('[Oo]'), '0')
        .replaceAll(RegExp('[Ss]'), '5')
        .replaceAll(RegExp('[Il|]'), '1')
        .replaceAll(RegExp('[Zz]'), '2');
    return int.tryParse(fixed);
  }

  /// The number a numbered line stands for in its block: the printed one
  /// when it fits, else the next free one (marked unsure); null when the
  /// block is full (a stray line).
  static (int, bool)? _assign(_HskRange range, int printed,
      {bool anyOrder = false}) {
    // A workbook prints some blocks in two columns (51 | 53, then 52 | 54):
    // a number of the block not used yet is taken as printed.
    if (anyOrder &&
        printed >= range.start &&
        printed <= range.end &&
        !range.items.any((it) => it.number == printed)) {
      if (printed >= range.expected) range.expected = printed + 1;
      return (printed, false);
    }
    if (range.expected > range.end) return null;
    // At most two lines can be lost between two read ones; a bigger jump
    // is a misread digit (or a stray mark on a picture page).
    final last = range.expected + 2 < range.end ? range.expected + 2 : range.end;
    if (printed >= range.expected && printed <= last) {
      range.expected = printed + 1;
      return (printed, false);
    }
    final n = range.expected;
    range.expected = n + 1;
    return (n, true);
  }

  /// Positions (token index) and letters of the choice markers of a line.
  static List<(int, String)> _markers(String line) {
    final tokens = line.split(RegExp(r'\s+'));
    return [
      for (var i = 0; i < tokens.length; i++)
        if (_letterToken.firstMatch(tokens[i]) case final m?) (i, m.group(1)!),
    ];
  }

  /// Lettered choices of some lines, by letter: `A 天 气 很 好 B …` →
  /// {A: 天气很好, B: …}. A letter the engine misread is absent.
  ///
  /// [pinyins] (HSK 1-2) is the pinyin line above each line: one piece per
  /// choice goes above it (`bàba\n爸爸`). [keepSpaces] keeps the spaces
  /// between the words of a choice (HSK 6 61-70: `包装 贸易 偏差`).
  static Map<String, String> _options(List<String> lines,
      {List<String>? pinyins, bool keepSpaces = false}) {
    final out = <String, String>{};
    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      final tokens = line.split(RegExp(r'\s+'));
      // A word bank on one line (`A 喝 B 看 CC 买 D 去 王 吃 下 走`):
      // where the next letter is due, a token the engine often reads for
      // that letter counts as the letter.
      final banked = _markers(line).length >= 2;
      String? letter;
      final lineLetters = <String>[];
      final buffer = <String>[];
      void flush() {
        final l = letter;
        if (l != null && buffer.isNotEmpty) {
          final words = keepSpaces
              ? [
                  for (final w in buffer)
                    if (RegExp(r'[一-鿿A-Za-z0-9]').hasMatch(w)) w,
                ].join(' ')
              : QuestionImportUtils.joinCjkSpaces(buffer.join(' '));
          out[l] = words.replaceAll(RegExp(r'^["“”]+|[\s.·]+$'), '').trim();
          if (!lineLetters.contains(l)) lineLetters.add(l);
        }
        buffer.clear();
      }

      for (final t in tokens) {
        final m = _letterToken.firstMatch(t);
        final next = letter == null
            ? null
            : String.fromCharCode(letter.codeUnitAt(0) + 1);
        if (m != null) {
          flush();
          var l = m.group(1)!;
          // `A 能 B 回 … E 有 E 太`: a letter read twice is the next one.
          if (banked && next != null && (l == letter || lineLetters.contains(l))) {
            l = next;
          }
          letter = l;
        } else if (banked &&
            next != null &&
            buffer.isNotEmpty &&
            (_letterMisreads[next]?.contains(t) ?? false)) {
          flush();
          letter = next;
        } else if (letter != null) {
          buffer.add(t);
        }
      }
      flush();
      final py = pinyins == null || li >= pinyins.length ? '' : pinyins[li];
      final parts = _pinyinParts(py, lineLetters.length);
      if (parts != null) {
        for (var k = 0; k < parts.length; k++) {
          out[lineLetters[k]] = '${parts[k]}\n${out[lineLetters[k]]}';
        }
      }
    }
    return out;
  }

  /// The text of some lines: each printed line joined on its own (the
  /// engine's spaces between characters go). HSK 1-2: each line under its
  /// pinyin. A dialogue line (`女：`), a ★ line and, with [lastApart], the
  /// last line start a new line; the other lines of a passage run on.
  static String _compose(List<String> lines, List<String> pinyins,
      {bool lastApart = false}) {
    final out = StringBuffer();
    var prevPinyin = false;
    for (var i = 0; i < lines.length; i++) {
      final l = QuestionImportUtils.joinCjkSpaces(
              lines[i].replaceFirst(_starNoise, '★ '))
          .trim();
      final py = i < pinyins.length ? _cleanPinyin(pinyins[i]) : '';
      if (i > 0 &&
          (py.isNotEmpty ||
              prevPinyin ||
              _speaker.hasMatch(l) ||
              l.startsWith('★') ||
              (lastApart && i == lines.length - 1))) {
        out.write('\n');
      }
      if (py.isNotEmpty) out.write('$py\n');
      out.write(l);
      prevPinyin = py.isNotEmpty;
    }
    return _cleanTail(_normalizeGaps(out.toString())
        .replaceFirst(RegExp(r'^[\s，,、.．:：]+'), '')
        .trim());
  }

  /// Free writing: one line per printed line; a line of words with no
  /// sentence mark keeps its spaces (HSK 5 99: `看望 至今 亲切`).
  static String _composeOpen(List<String> lines) => [
        for (final l in lines)
          RegExp(r'[，。？！：；,.?!:;]').hasMatch(l)
              ? QuestionImportUtils.joinCjkSpaces(l).trim()
              : l.trim().replaceAll(RegExp(r'\s+'), ' '),
      ].where((l) => l.isNotEmpty).join('\n');

  /// A question shaped by its level's format ([_templateFor]).
  void _fillTemplate(HskSlot slot, _HskRawItem? raw, _HskRange range, _HskTemplate tpl) {
    slot.fromTemplate = true;
    final grp = raw?.group ??
        range.groups.where((g) => slot.number >= g.start && slot.number <= g.end).firstOrNull;
    final groupShared = grp == null
        ? const <String, String>{}
        : _options(grp.optionLines, pinyins: grp.optionPinyin);
    final shared = groupShared.length >= 2
        ? groupShared
        : _options(range.sharedOptionLines, pinyins: range.sharedPinyin);
    slot.form = tpl.form;
    slot.wantPictures = tpl.pictures;
    slot.examplePictures = tpl.examples;
    if (tpl.pictures != 0) {
      slot.picturePage = range.page;
      slot.picturePageEnd = range.lastPage;
    }
    final own = raw == null
        ? const <String, String>{}
        : _options(raw.optionLines,
            pinyins: raw.optionPinyin, keepSpaces: tpl.wordSpaces);
    var prompt = raw == null
        ? ''
        : _compose(raw.lines, raw.linePinyin, lastApart: own.length >= 2);
    switch (tpl.form) {
      case HskForm.trueFalse:
        final i = prompt.indexOf('★');
        if (i >= 0) {
          final before = prompt.substring(0, i).trim();
          final statement = prompt
              .substring(i + 1)
              .trim()
              .replaceFirst(RegExp(r'^[A-Za-z]{1,3}\s+'), '');
          prompt = before.isEmpty ? '★ $statement' : '$before\n★ $statement';
        }
      case HskForm.picture:
        if (slot.skill == 'listening') prompt = '';
      case HskForm.choice:
        if (own.isNotEmpty) {
          final (list, incomplete) = _optionList(own);
          // A comma at the end is a mark from the next column (HSK 5 34).
          slot.options = [
            for (final o in list) o.replaceFirst(RegExp(r'\s*[，,]$'), ''),
          ];
          slot.optionsIncomplete = incomplete;
        }
      case HskForm.matching:
      case HskForm.wordBank:
        var (list, incomplete) = _optionList(shared);
        final needed = grp != null && groupShared.length >= 2
            ? grp.end - grp.start + 1
            : range.end - range.start + 1;
        if (list.length < needed) {
          list = [...list, for (var i = list.length; i < needed; i++) ''];
          incomplete = true;
        }
        slot.options = list;
        slot.optionsIncomplete = incomplete;
        if (grp != null && groupShared.length >= 2 && raw == null) {
          slot.missing = false;
        }
      case HskForm.reorder:
        if (own.isNotEmpty) {
          // HSK 4 56-65: the sentences A, B, C to put in order.
          slot.segments = [
            for (final e in (own.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
              if (e.value
                      .replaceAll(RegExp(r'[＿_]+'), '')
                      .replaceAll(RegExp(r'[\s，,。.、]+$'), '')
                      .trim()
                  case final s when s.isNotEmpty)
                s,
          ];
        } else if (raw != null) {
          slot.segments = [
            for (final t in raw.lines.join(' ').split(RegExp(r'\s+')))
              if (t.replaceAll(RegExp(r'["“”‘’「」。，,.·\-]'), '').isNotEmpty)
                t.replaceAll(RegExp(r'["“”‘’「」]'), ''),
          ];
        }
        prompt = '';
      case HskForm.sentenceWithWord:
        // The word is printed on the number's line; a later line is a
        // stray mark read off the picture (HSK 4 97: 寄 + 世).
        final first = raw?.lines.firstWhere((l) => _cjk.hasMatch(l),
                orElse: () => prompt) ??
            prompt;
        slot.keyword = first.replaceAll(RegExp(r'[^一-鿿]'), '');
        prompt = range.instruction.isNotEmpty ? range.instruction : '看图，用词造句。';
      case HskForm.open:
        if (raw != null) {
          prompt = _composeOpen(raw.lines);
        } else {
          final article = _compose(range.leadText, const []);
          prompt = [
            if (range.instruction.isNotEmpty) range.instruction,
            for (final l in range.intro) QuestionImportUtils.joinCjkSpaces(l).trim(),
            if (article.isNotEmpty) '\n$article',
          ].join('\n').trim();
          if (prompt.isNotEmpty) slot.missing = false;
        }
    }
    if (grp != null && grp.passage.isNotEmpty) {
      final passage = _compose(grp.passage, grp.passagePinyin);
      prompt = '$passage\n\n${prompt.isEmpty ? '第${slot.number}题' : prompt}';
    }
    slot.prompt = prompt;
  }

  /// Letters A… up to the last one found; a gap is an empty choice.
  static (List<String>, bool incomplete) _optionList(Map<String, String> byLetter) {
    if (byLetter.isEmpty) return (const [], false);
    final last = byLetter.keys.map((k) => k.codeUnitAt(0)).reduce((a, b) => a > b ? a : b);
    final list = <String>[];
    var incomplete = false;
    for (var c = 65; c <= last; c++) {
      final text = byLetter[String.fromCharCode(c)] ?? '';
      if (text.isEmpty) incomplete = true;
      list.add(text);
    }
    return (list, incomplete);
  }

  (String, int?) _codeAndLevel() {
    final votes = <String, int>{};
    int? levelWord;
    for (final page in pages) {
      for (final m in _code.allMatches(page)) {
        final code = 'H${m.group(1)}${m.group(2)}${m.group(3)}';
        votes[code] = (votes[code] ?? 0) + 1;
      }
      final w = _levelWord.firstMatch(QuestionImportUtils.joinCjkSpaces(page));
      if (w != null) levelWord ??= _chineseDigits[w.group(1)];
    }
    if (votes.isEmpty) return ('', levelWord);
    final code = (votes.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .first
        .key;
    final level = int.tryParse(code.substring(1, 2));
    return (
      code,
      level != null && level >= 1 && level <= 6 ? level : levelWord,
    );
  }

  HskPaperDraft _toDraft(String code, int? level, List<_HskRange> ranges) {
    // Questions per skill from the level's standard format.
    final format = level == null || standardCourse
        ? null
        : standardTestFormats()
            .where((f) => f.family == TestFamily.hsk && f.levelKey == '$level')
            .firstOrNull;
    final expected = <String, int>{};
    final skillOf = <int, String>{};
    var total = 0;
    if (format != null) {
      for (final part in format.parts) {
        final skill = part.skill.value;
        expected[skill] = (expected[skill] ?? 0) + part.questions;
        for (var i = 0; i < part.questions; i++) {
          skillOf[++total] = skill;
        }
      }
    } else {
      for (final r in ranges) {
        if (r.end > total) total = r.end;
        if (standardCourse) {
          final skill = _skillFromSection(r.section);
          expected[skill] = (expected[skill] ?? 0) + r.end - r.start + 1;
        }
      }
    }

    // A block's pictures run to the page before the next block starts.
    for (var i = 0; i < ranges.length; i++) {
      final next = i + 1 < ranges.length ? ranges[i + 1].page : pages.length + 1;
      ranges[i].lastPage = next - 1 < ranges[i].page ? ranges[i].page : next - 1;
    }
    final rangeOf = <int, _HskRange>{};
    for (final r in ranges) {
      for (var n = r.start; n <= r.end; n++) {
        rangeOf.putIfAbsent(n, () => r);
      }
    }
    final itemOf = <int, _HskRawItem>{};
    for (final r in ranges) {
      for (final it in r.items) {
        itemOf.putIfAbsent(it.number, () => it);
      }
    }

    final slots = <HskSlot>[];
    for (var n = 1; n <= total; n++) {
      final range = rangeOf[n];
      final skill = skillOf[n] ?? _skillFromSection(range?.section ?? '');
      final raw = itemOf[n];
      final slot = HskSlot(
        number: n,
        skill: skill,
        section: range?.section ?? '',
        page: raw?.page ?? range?.page ?? 0,
        missing: raw == null,
        unsure: raw?.unsure ?? false,
      );
      final tpl = standardCourse ? null : _templateFor(level, n);
      if (tpl != null && range != null) {
        _fillTemplate(slot, raw, range, tpl);
      } else {
        _fill(slot, raw, range);
      }
      slot.paperLevel = level;
      slots.add(slot);
    }
    // A missing slot takes the form most of its block has.
    for (final slot in slots.where((s) => s.missing && !s.fromTemplate)) {
      final range = rangeOf[slot.number];
      if (range == null) continue;
      final forms = <String, int>{};
      for (final s in slots) {
        if (!s.missing && rangeOf[s.number] == range) {
          forms[s.form] = (forms[s.form] ?? 0) + 1;
        }
      }
      if (forms.isEmpty) continue;
      slot.form = (forms.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .first
          .key;
      if (slot.form == HskForm.picture) slot.picturePage = range.page;
      if (slot.form == HskForm.matching || slot.form == HskForm.wordBank) {
        final (shared, incomplete) =
            _optionList(_options(range.sharedOptionLines));
        final needed = range.end - range.start + 1;
        slot.options = [
          ...shared,
          for (var i = shared.length; i < needed; i++) '',
        ];
        slot.optionsIncomplete = incomplete || shared.length < needed;
      }
    }
    // Questions of one block have as many choices as each other (A B C on
    // HSK 3): a shorter list lost a letter.
    for (final range in ranges) {
      final block = [
        for (final s in slots)
          if (rangeOf[s.number] == range && s.form == HskForm.choice) s,
      ];
      if (block.length < 2) continue;
      final counts = <int, int>{};
      for (final s in block) {
        counts[s.options.length] = (counts[s.options.length] ?? 0) + 1;
      }
      final usual = (counts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .first
          .key;
      for (final s in block) {
        if (s.options.isNotEmpty && s.options.length < usual) {
          s.options = [
            ...s.options,
            for (var i = s.options.length; i < usual; i++) '',
          ];
          s.optionsIncomplete = true;
        }
      }
    }
    // A question whose form differs from most of its block (a word-bank
    // sentence read without its gap looks like a matching one).
    return HskPaperDraft(
      code: code,
      level: level,
      title: [if (level != null) 'HSK $level', if (code.isNotEmpty) code]
          .join(' · '),
      slots: slots,
      expected: expected,
    )..markOddForms();
  }

  static String _skillFromSection(String section) {
    if (section.contains('听力')) return 'listening';
    if (section.contains('书写') || section.contains('复习')) return 'writing';
    return 'reading';
  }

  /// Decides the form of one question and fills its fields.
  void _fill(HskSlot slot, _HskRawItem? raw, _HskRange? range) {
    final shared = range == null
        ? const <String, String>{}
        : _options(range.sharedOptionLines);
    if (raw == null) return;
    final text = raw.lines.join('\n');
    // Each printed line joined on its own (the engine's spaces between
    // characters go); wrapped lines of a passage run on, and the last line
    // stays apart when the question has its own choices (passage, then
    // the ★ question).
    final lines = [
      for (final l in raw.lines)
        QuestionImportUtils.joinCjkSpaces(l.replaceFirst(_starNoise, '★ ')),
    ];
    final own = _options(raw.optionLines);
    final body = own.length >= 2 && lines.length >= 2
        ? '${lines.sublist(0, lines.length - 1).join()}\n${lines.last}'
        : lines.join();
    final joined = _cleanTail(_normalizeGaps(body)
        .replaceFirst(RegExp(r'^[\s，,、.．:：]+'), '')
        .trim());
    final cjkCount = _cjk.allMatches(joined).length;

    if (standardCourse && range?.kind != null) {
      if (_fillCourse(slot, raw, range!, joined, text, own, shared)) return;
    }

    if (slot.skill == 'writing') {
      if (raw.pinyin.isNotEmpty || joined.contains('（ ）')) {
        slot.form = HskForm.pinyinChar;
        slot.keyword = raw.pinyin;
        slot.prompt = joined;
        if (raw.pinyin.isEmpty) slot.unsure = true;
        return;
      }
      slot.form = HskForm.reorder;
      slot.segments = [
        for (final t in text.split(RegExp(r'\s+')))
          if (t.replaceAll(RegExp(r'["“”‘’「」。，,.·\-]'), '').isNotEmpty)
            t.replaceAll(RegExp(r'["“”‘’「」]'), ''),
      ];
      return;
    }

    if (own.length >= 2) {
      final (list, incomplete) = _optionList(own);
      slot.form = HskForm.choice;
      slot.options = list;
      slot.optionsIncomplete = incomplete;
      slot.prompt = joined;
      return;
    }
    // A listening line with no real sentence is a picture question (the
    // engine finds stray marks on a picture page).
    if (slot.skill == 'listening' && cjkCount < 4) {
      slot.form = HskForm.picture;
      slot.picturePage = range?.page ?? raw.page;
      return;
    }
    if (slot.skill == 'listening' || joined.contains('★')) {
      // A listening statement to judge (★ … ( )); the ★ is often misread.
      slot.form = HskForm.trueFalse;
      final statement = joined.contains('★')
          ? joined.substring(joined.indexOf('★') + 1)
          : joined;
      // Stray Latin marks before the statement (`★ Kk 说话人…`).
      slot.prompt = '★ ${statement.trim().replaceFirst(RegExp(r'^[A-Za-z]{1,3}\s+'), '')}';
      return;
    }
    if (shared.length >= 2) {
      var (list, incomplete) = _optionList(shared);
      // A shared list has at least one choice per question of its block; a
      // shorter one lost its last letters (an `E` read as `王`).
      final needed = range == null ? 0 : range.end - range.start + 1;
      if (list.length < needed) {
        list = [...list, for (var i = list.length; i < needed; i++) ''];
        incomplete = true;
      }
      // A gap inside the sentence takes a word from the bank; a bracket at
      // the end is where the letter of a matching sentence goes.
      slot.form = _hasMidGap(joined) ? HskForm.wordBank : HskForm.matching;
      slot.options = list;
      slot.optionsIncomplete = incomplete;
      slot.prompt = joined;
      return;
    }
    slot.form = HskForm.choice;
    slot.prompt = joined;
  }

  static final _pairAtEnd =
      RegExp(r'[（(]\s*([一-鿿])\s*[、，,/]\s*([一-鿿])\s*[)）]\s*$');

  /// A Standard Course question whose form its block gives; false = the
  /// HSK rules decide.
  bool _fillCourse(
    HskSlot slot,
    _HskRawItem raw,
    _HskRange range,
    String joined,
    String text,
    Map<String, String> own,
    Map<String, String> shared,
  ) {
    String blanks(String t) => t.replaceAll(RegExp(r'＿+'), '____');
    switch (range.kind) {
      case HskForm.charPair:
        // Two blanks and two characters (`（很、跟）`): pick the order.
        final pair = _pairAtEnd.firstMatch(joined);
        final prompt = blanks(joined.replaceFirst(_pairAtEnd, '').trim());
        slot.form = HskForm.choice;
        slot.prompt = prompt;
        if (pair != null) {
          final a = pair.group(1)!, b = pair.group(2)!;
          slot.options = ['$a … $b', '$b … $a'];
        } else {
          slot.options = ['', ''];
          slot.optionsIncomplete = true;
        }
        if ('____'.allMatches(prompt).length != 2) slot.unsure = true;
        return true;
      case HskForm.open:
        // Many right answers (make words): a teacher marks them.
        slot.form = HskForm.open;
        slot.prompt = blanks(joined);
        return true;
      case HskForm.fillBlanks:
        // Fill in from the textbook text: one typed answer per blank,
        // entered while proofreading (owner 2026-11-25).
        slot.form = HskForm.fillBlanks;
        slot.prompt = blanks(joined);
        return true;
      case HskForm.reorder:
        slot.form = HskForm.reorder;
        slot.segments = [
          for (final t in text.split(RegExp(r'\s+')))
            if (t.replaceAll(RegExp(r'["“”‘’「」。，,.·\-]'), '').isNotEmpty)
              t.replaceAll(RegExp(r'["“”‘’「」]'), ''),
        ];
        return true;
      case HskForm.picture:
        slot.form = HskForm.picture;
        slot.picturePage = range.page;
        return true;
      default:
        return false;
    }
  }

  /// A gap with words after it (not only the answer bracket at the end).
  static bool _hasMidGap(String text) {
    final i = text.indexOf('（ ）');
    if (i < 0) return false;
    final after = text.substring(i + 3).replaceAll(RegExp(r'[\s。，,.!?！？]'), '');
    return after.isNotEmpty;
  }

  /// What the engine leaves after the last sentence mark: half an answer
  /// bracket (`… (`, `… ？(0`) or a Latin mark or two (`… 水？CC`).
  static String _cleanTail(String text) => text
      .replaceFirst(RegExp(r'\s*[(（〈][^)）]{0,2}$'), '')
      .replaceFirst(RegExp(r'(?<=[。？！?!])\s*[A-Za-z0-9]{1,3}$'), '')
      .trim();

  /// `〈 )`, `( )`, a lone `)` → the gap mark `（ ）`.
  static String _normalizeGaps(String text) {
    var out = text.replaceAll(RegExp(r'[（(〈<]\s*[-_—]*\s*[)）]'), '（ ）');
    if (!out.contains('（ ）') && !out.contains(RegExp(r'[(（]'))) {
      out = out.replaceFirst(RegExp(r'\s*[)）]'), '（ ）');
    }
    // The engine's spaces around the gap go too (the brackets are not
    // Chinese characters, so joinCjkSpaces leaves them).
    return out.replaceAll(RegExp(r'\s*（ ）\s*'), '（ ）');
  }
}
