import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/question_bank_item.dart';
import '../../services/firestore_service.dart';
import '../../services/list_pages_service.dart';

/// Where the Explanations page reads and writes. The app uses
/// [FirestoreExplanationsSource]; tests pass a fake.
abstract class ExplanationsSource {
  Stream<List<QuestionBankItem>> watchSheet(String key);

  /// Question id → explanation; an empty text removes it.
  Future<void> save(Map<String, String> byId);
}

class FirestoreExplanationsSource implements ExplanationsSource {
  FirestoreExplanationsSource(this._firestore);
  final FirestoreService _firestore;

  @override
  Stream<List<QuestionBankItem>> watchSheet(String key) =>
      ListPagesService(_firestore).watchSheet(key);

  @override
  Future<void> save(Map<String, String> byId) =>
      _firestore.setQuestionBankExplanations(byId);
}

/// What **Paste many** did: the numbers filled in, and those the worksheet
/// does not have.
class ExplanationsPasted {
  const ExplanationsPasted(this.filled, this.unknown);
  final List<int> filled;
  final List<int> unknown;
}

/// The explanations of one worksheet (owner 2026-12-22): every question
/// with a box for why its answer is right, typed or pasted, saved together.
class ExplanationsViewModel extends ChangeNotifier {
  ExplanationsViewModel(this._source, this.sheetKey) {
    listen();
  }

  final ExplanationsSource _source;
  final String sheetKey;
  StreamSubscription<List<QuestionBankItem>>? _sub;

  /// Null until the first questions arrive, and when the worksheet is gone.
  QuestionBankSheet? sheet;
  bool loading = true;
  Object? error;
  bool saving = false;

  /// Typed and not saved yet: question id → text.
  final Map<String, String> _edited = {};

  void listen() {
    _sub?.cancel();
    loading = true;
    error = null;
    _sub = _source.watchSheet(sheetKey).listen((items) {
      sheet = QuestionBankSheet.group(items)
          .where((s) => s.key == sheetKey)
          .firstOrNull;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (Object e) {
      loading = false;
      error = e;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<QuestionBankItem> get items => sheet?.items ?? const [];

  String textOf(QuestionBankItem item) =>
      _edited[item.id] ?? item.question.explanation;

  void setText(QuestionBankItem item, String text) {
    _edited[item.id] = text;
    notifyListeners();
  }

  /// What [save] would write.
  Map<String, String> get changes => {
        for (final item in items)
          if (textOf(item).trim() != item.question.explanation.trim())
            item.id: textOf(item).trim(),
      };

  bool get dirty => changes.isNotEmpty;

  /// Questions with an explanation, the unsaved ones included.
  int get done => items.where((i) => textOf(i).trim().isNotEmpty).length;

  /// Fills the boxes from `12. text` lines ([parse]); nothing is saved.
  ExplanationsPasted paste(String text) {
    final filled = <int>[];
    final unknown = <int>[];
    for (final e in parse(text).entries) {
      final index = sheet?.indexOfNumber(e.key);
      if (index == null) {
        unknown.add(e.key);
      } else {
        _edited[items[index].id] = e.value;
        filled.add(e.key);
      }
    }
    if (filled.isNotEmpty) notifyListeners();
    return ExplanationsPasted(filled, unknown);
  }

  // A number, then a stop or a space; `3.5` is not a question number.
  static final _numbered =
      RegExp(r'^\s*[（(]?(\d{1,3})(?:\s*[.．、:：)）]\s*(?!\d)|\s+)(\S.*)$');

  /// Question number → text. A line without a number belongs to the
  /// question above it; a number given twice keeps the last text.
  static Map<int, String> parse(String text) {
    final out = <int, String>{};
    int? current;
    for (final line in text.split('\n')) {
      final m = _numbered.firstMatch(line);
      if (m != null) {
        current = int.parse(m.group(1)!);
        out[current] = m.group(2)!.trim();
      } else if (current != null && line.trim().isNotEmpty) {
        out[current] = '${out[current]}\n${line.trim()}';
      }
    }
    return out;
  }

  /// Saves the changed texts; returns how many. On an error the typed
  /// texts stay and the error is thrown.
  Future<int> save() async {
    final sent = changes;
    if (sent.isEmpty || saving) return 0;
    saving = true;
    notifyListeners();
    try {
      await _source.save(sent);
      final now = sheet;
      if (now != null) {
        sheet = QuestionBankSheet(key: now.key, items: [
          for (final i in now.items)
            sent.containsKey(i.id)
                ? i.copyWith(
                    question: i.question.copyWith(explanation: sent[i.id]))
                : i,
        ]);
      }
      // What was typed while saving stays as a change.
      _edited.removeWhere((id, text) => text.trim() == sent[id]);
      return sent.length;
    } finally {
      saving = false;
      notifyListeners();
    }
  }
}
