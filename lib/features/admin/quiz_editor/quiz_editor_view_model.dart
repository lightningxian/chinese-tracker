import 'package:flutter/foundation.dart';

import '../../../services/quiz_admin_service.dart';

/// The Quiz editor's logic (owner 2026-12-21): one HSK level open at a time;
/// every change saves the whole list at once (no unsaved state), with the
/// version it was loaded at, so another admin's save is never overwritten.
class QuizEditorViewModel extends ChangeNotifier {
  QuizEditorViewModel(this._source);

  final QuizAdminSource _source;

  int _hsk = 1;
  QuizWordList? _list;
  bool _loading = false;
  bool _saving = false;
  Object? _error;
  String _query = '';
  bool _onlyNoEnglish = false;
  int _page = 0;
  bool _disposed = false;

  /// Rows on one page of the table.
  static const pageSize = 50;

  int get hsk => _hsk;
  QuizWordList? get list => _list;
  List<QuizWord> get words => _list?.words ?? const [];
  bool get loading => _loading;
  bool get saving => _saving;
  Object? get error => _error;
  String get query => _query;

  /// Only the words without English (owner 2026-12-21: the count opens them).
  bool get onlyNoEnglish => _onlyNoEnglish;
  QuizRules get rules => _list?.rules ?? const QuizRules();

  /// Words without English (the Quiz shows Indonesian only for them).
  int get missingEnglish => words.where((w) => !w.hasEnglish).length;

  /// The words that match the search (Chinese, pinyin with or without
  /// tones, or a meaning), with their place in the list.
  List<(int, QuizWord)> get shown {
    final q = _plain(_query);
    return [
      for (final (i, w) in words.indexed)
        if ((!_onlyNoEnglish || !w.hasEnglish) &&
            (q.isEmpty ||
                w.s.contains(_query.trim()) ||
                _plain(w.p).contains(q) ||
                w.indonesian.toLowerCase().contains(q) ||
                w.english.toLowerCase().contains(q)))
          (i, w),
    ];
  }

  int get pageCount => (shown.length / pageSize).ceil();

  /// The open page, kept inside the list after a delete.
  int get page => pageCount == 0 ? 0 : _page.clamp(0, pageCount - 1);

  /// The rows of the open page.
  List<(int, QuizWord)> get pageRows {
    final all = shown;
    final from = page * pageSize;
    return all.sublist(from, (from + pageSize).clamp(0, all.length));
  }

  void setPage(int page) {
    _page = page;
    _notify();
  }

  void setOnlyNoEnglish(bool on) {
    _onlyNoEnglish = on;
    _page = 0;
    _notify();
  }

  /// Lower case without tone marks or spaces: "Bú kèqi" -> "bukeqi".
  static String _plain(String text) {
    const from = 'āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü';
    const to = 'aaaaeeeeiiiioooouuuuvvvvv';
    final b = StringBuffer();
    for (final ch in text.toLowerCase().runes.map(String.fromCharCode)) {
      final k = from.indexOf(ch);
      if (k >= 0) {
        b.write(to[k]);
      } else if (ch.trim().isNotEmpty) {
        b.write(ch);
      }
    }
    return b.toString();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void search(String text) {
    _query = text;
    _page = 0;
    _notify();
  }

  Future<void> open(int hsk) async {
    // After a save the same level opens again: the search, the filter and
    // the page stay.
    if (hsk != _hsk) {
      _query = '';
      _onlyNoEnglish = false;
      _page = 0;
    }
    _hsk = hsk;
    _loading = true;
    _error = null;
    _notify();
    try {
      final list = await _source.load(hsk);
      if (hsk != _hsk) return; // another level was opened meanwhile
      _list = list;
    } catch (e) {
      if (hsk == _hsk) _error = e;
    } finally {
      if (hsk == _hsk) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<void> _save(List<QuizWord> next) async {
    final list = _list;
    if (list == null) return;
    _saving = true;
    _notify();
    try {
      await _source.saveWords(list.hsk, next, baseVersion: list.version);
    } finally {
      _saving = false;
    }
    // Read back: English filled in by the server, new counts and version.
    await open(list.hsk);
  }

  /// Saves [word] at [index] (null = a new word at the end).
  Future<void> saveWord(int? index, QuizWord word) {
    final next = [...words];
    if (index == null) {
      next.add(word);
    } else {
      next[index] = word;
    }
    return _save(next);
  }

  Future<void> deleteWord(int index) => _save([...words]..removeAt(index));

  /// Replaces the whole list (an import).
  Future<void> replaceAll(List<QuizWord> next) => _save(next);

  /// Back to the built-in list of this HSK level.
  Future<void> reset() async {
    final list = _list;
    if (list == null) return;
    _saving = true;
    _notify();
    try {
      await _source.reset(list.hsk, baseVersion: list.version);
    } finally {
      _saving = false;
    }
    await open(list.hsk);
  }

  Future<void> saveRules(QuizRules next) async {
    _saving = true;
    _notify();
    try {
      await _source.saveRules(next);
    } finally {
      _saving = false;
    }
    await open(_hsk);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
