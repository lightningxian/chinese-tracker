import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/session/active_firebase.dart';
import '../../core/utils/answer_key_parser.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';
import '../../services/bank_usage.dart';
import '../../services/exercise_book/exercise_book.dart';
import '../../services/firestore_service.dart';
import '../../services/question_bank_media_service.dart';

/// Where the check page of an Exercise Book reads and writes. The app uses
/// [FirestoreExerciseBookBankSource]; tests pass a fake.
abstract class ExerciseBookBankSource {
  /// Worksheet code → the ids of its questions in the bank; codes that are
  /// not there are left out.
  Future<Map<String, List<String>>> inBank(List<String> codes);

  /// The exercises and test codes that use a worksheet or its questions.
  Future<BankUsage> usage(String code, List<String> questionIds);

  /// Stores a picture (JPEG) and returns its address.
  Future<String> uploadPicture(Uint8List bytes, String name);

  /// Writes a worksheet and deletes [replaceIds] in one go.
  Future<void> saveSheet(List<QuestionBankItem> items, List<String> replaceIds);
}

class FirestoreExerciseBookBankSource implements ExerciseBookBankSource {
  FirestoreExerciseBookBankSource(this._firestore, this._media, this._ownerId);

  final FirestoreService _firestore;
  final QuestionBankMediaService _media;
  final String _ownerId;

  @override
  Future<Map<String, List<String>>> inBank(List<String> codes) async {
    // Firestore takes at most 30 values in one query.
    final snaps = await Future.wait([
      for (var i = 0; i < codes.length; i += 30)
        ActiveFirebase.firestore
            .collection(AppConstants.questionBankCollection)
            .where('sheetCode', whereIn: codes.skip(i).take(30).toList())
            .get(),
    ]);
    final out = <String, List<String>>{};
    for (final d in snaps.expand((s) => s.docs)) {
      out.putIfAbsent('${d.data()['sheetCode']}', () => []).add(d.id);
    }
    return out;
  }

  @override
  Future<BankUsage> usage(String code, List<String> questionIds) =>
      bankUsage(sheets: [code], questionIds: questionIds);

  @override
  Future<String> uploadPicture(Uint8List bytes, String name) => _media
      .uploadBytes(_ownerId, bytes, fileName: name, contentType: 'image/jpeg');

  @override
  Future<void> saveSheet(
          List<QuestionBankItem> items, List<String> replaceIds) =>
      _firestore.saveQuestionBankSheet(items, replaceIds: replaceIds);
}

/// What the page knows about one worksheet beside its questions.
class _SheetState {
  bool ticked = true;
  bool open = false;
  bool edited = false;
  bool saved = false;

  /// Its questions that are in the bank now.
  List<String> bankIds = const [];

  /// Set when an exercise or a test uses it: it cannot be replaced.
  BankUsage? usage;
}

/// The check page of an Exercise Book (owner 2026-12-24): every worksheet
/// the reader found, its answers to look over and fill in, saved together.
/// Worksheets and questions are named by their position in the book.
class ExerciseBookCheckViewModel extends ChangeNotifier {
  ExerciseBookCheckViewModel(this.book, this.ownerId, this._source)
      : _sheets = [...book.sheets],
        _states = [for (final _ in book.sheets) _SheetState()],
        _level = AppConstants.hskLevels.contains(book.level)
            ? book.level
            : AppConstants.hskLevels.first;

  /// As the reader gave it; the edited worksheets are in [sheets].
  final ExerciseBook book;
  final String ownerId;
  final ExerciseBookBankSource _source;
  final List<BookSheet> _sheets;
  final List<_SheetState> _states;

  /// Pictures sent at the same time.
  static const uploadsAtOnce = 4;

  String _level;
  bool _disposed = false;

  bool loaded = false;
  Object? loadError;

  bool saving = false;

  /// Worksheets done and to do in this press of the button.
  int saveDone = 0;
  int saveTotal = 0;

  /// The worksheet that could not be saved, and why.
  int? failedSheet;
  Object? saveError;

  /// Typed answers as typed, so a half-typed one is not lost when its card
  /// scrolls away: (worksheet, question) → text.
  final Map<(int, int), String> _typed = {};

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // ---------------------------------------------------------------- loading

  /// Which worksheets are in the bank already, and who uses them.
  Future<void> load() async {
    loaded = false;
    loadError = null;
    _changed();
    try {
      final ids = await _source.inBank([for (final s in _sheets) s.code]);
      final usages = await Future.wait([
        for (final s in _sheets)
          if (ids[s.code] case final sheetIds?)
            _source.usage(s.code, sheetIds)
          else
            Future.value(const BankUsage()),
      ]);
      for (final (i, state) in _states.indexed) {
        if (state.saved) continue;
        _setUsage(state, ids[_sheets[i].code] ?? const [], usages[i]);
      }
      loaded = true;
    } catch (e) {
      loadError = e;
    }
    _changed();
  }

  void _setUsage(_SheetState state, List<String> ids, BankUsage usage) {
    state.bankIds = ids;
    state.usage = usage.isEmpty ? null : usage;
    if (state.usage != null) state.ticked = false;
  }

  // ------------------------------------------------------------- worksheets

  List<BookSheet> get sheets => List.unmodifiable(_sheets);

  bool isTicked(int s) => _states[s].ticked;
  bool isOpen(int s) => _states[s].open;
  bool isSaved(int s) => _states[s].saved;

  /// Questions of this worksheet in the bank now, which saving replaces.
  int bankCount(int s) => _states[s].bankIds.length;

  /// Who uses the worksheet, or null: a used one cannot be replaced.
  BankUsage? usageOf(int s) => _states[s].usage;

  bool canTick(int s) =>
      !saving && !_states[s].saved && _states[s].usage == null;

  /// Its answers can be changed: not while saving, once saved, or when it
  /// cannot be saved at all.
  bool canEdit(int s) => canTick(s);

  void setTicked(int s, bool ticked) {
    if (!canTick(s)) return;
    _states[s].ticked = ticked;
    _changed();
  }

  void tickAll(bool ticked) {
    for (var s = 0; s < _states.length; s++) {
      if (canTick(s)) _states[s].ticked = ticked;
    }
    _changed();
  }

  void toggleOpen(int s) {
    _states[s].open = !_states[s].open;
    _changed();
  }

  String get level => _level;
  set level(String value) {
    if (saving || value == _level) return;
    _level = value;
    _changed();
  }

  // ----------------------------------------------------------------- counts

  static int _missing(BookSheet s) => s.questions.length - s.answered;

  /// Questions of a worksheet still without an answer.
  int missingIn(int s) => _missing(_sheets[s]);

  int get questionCount => _sheets.fold(0, (n, s) => n + s.questions.length);

  /// Questions of the book still without an answer.
  int get missingCount => _sheets.fold(0, (n, s) => n + _missing(s));

  /// Questions with an answer, free writing not counted.
  int get answerCount => _sheets
      .expand((s) => s.questions)
      .where((q) => !q.type.isTeacherMarked && !q.needsAnswer)
      .length;

  /// The whole book is marked by a teacher: no answers to look for.
  bool get teacherMarked => _sheets.every((s) => s.teacherMarked);

  /// What the next press of the button saves.
  List<int> get toSave => [
        for (final (i, state) in _states.indexed)
          if (state.ticked && !state.saved) i,
      ];
  int get tickedSheets => toSave.length;
  int get tickedQuestions =>
      toSave.fold(0, (n, i) => n + _sheets[i].questions.length);
  int get tickedMissing => toSave.fold(0, (n, i) => n + missingIn(i));

  /// Something typed or chosen would be lost by leaving now.
  bool get dirty => _states.any((s) => s.edited && !s.saved);

  /// Codes of the worksheets saved so far, in the book's order.
  List<String> get savedCodes => [
        for (final (i, state) in _states.indexed)
          if (state.saved) _sheets[i].code,
      ];

  /// What the reader was not sure about, without what is answered by now.
  List<BookIssue> issuesOf(int s) {
    final sheet = _sheets[s];
    bool open(int number) =>
        number < 1 ||
        number > sheet.questions.length ||
        sheet.questions[number - 1].needsAnswer;
    return [
      for (final issue in sheet.issues)
        if (issue.kind != BookIssueKind.missingAnswer &&
            issue.kind != BookIssueKind.answerNotMatched)
          issue
        else if (issue.numbers.where(open).toList() case final left
            when left.isNotEmpty)
          BookIssue(issue.kind, left),
    ];
  }

  // ---------------------------------------------------------------- answers

  BookQuestion _question(int s, int q) => _sheets[s].questions[q];

  void _put(int s, int q, BookQuestion question) {
    _sheets[s] = _sheets[s].copyWith(
      questions: [..._sheets[s].questions]..[q] = question,
    );
  }

  void _edit(int s, int q, BookQuestion question) {
    _put(s, q, question);
    _states[s].edited = true;
    _changed();
  }

  void setChoice(int s, int q, int index) {
    if (canEdit(s)) _edit(s, q, _question(s, q).withChoice(index));
  }

  static final _slash = RegExp(r'\s*[/／]\s*');

  /// What the answer field of a typed or word-order question shows.
  String textOf(int s, int q) {
    final typed = _typed[(s, q)];
    if (typed != null) return typed;
    final question = _question(s, q);
    final data = question.item.question;
    if (question.type == ExerciseType.composeSentences) {
      return question.needsAnswer
          ? ''
          : [data.segments.join(), ...data.altOrders].join(' / ');
    }
    return data.options.join(' / ');
  }

  /// The right answers of a typed question, several with ` / ` between.
  void setAccepted(int s, int q, String text) {
    if (!canEdit(s)) return;
    _typed[(s, q)] = text;
    _edit(
      s,
      q,
      _question(s, q).withAccepted([
        for (final a in text.split(_slash))
          if (a.trim().isNotEmpty) a.trim(),
      ]),
    );
  }

  /// The sentence of a word-order question, several with ` / ` between. A
  /// sentence with other words is no answer ([orderIsWrong]).
  void setOrder(int s, int q, String text) {
    if (!canEdit(s)) return;
    _typed[(s, q)] = text;
    final question = _question(s, q);
    final key = AnswerKeyParser.wordOrder(wordsOf(s, q), text);
    _edit(
      s,
      q,
      key == null
          ? question.copyWith(item: question.item.copyWith(keyMissing: true))
          : question.withOrder(key.order, key.also),
    );
  }

  /// The words of a word-order question, as the reader gave them.
  List<String> wordsOf(int s, int q) =>
      book.sheets[s].questions[q].item.question.segments;

  /// The typed sentence does not use exactly the words.
  bool orderIsWrong(int s, int q) =>
      (_typed[(s, q)] ?? '').trim().isNotEmpty && _question(s, q).needsAnswer;

  // ----------------------------------------------------------------- saving

  bool get canSave => loaded && !saving && toSave.isNotEmpty;

  /// Saves the ticked worksheets in order and returns every saved code. It
  /// stops at the first one that fails ([failedSheet], [saveError]); the
  /// next press goes on from there.
  Future<List<String>> save() async {
    if (!canSave) return savedCodes;
    final work = toSave;
    saving = true;
    saveDone = 0;
    saveTotal = work.length;
    failedSheet = null;
    saveError = null;
    _changed();
    // The last one first: the bank lists the newest on top, so the first
    // package ends there.
    for (final s in work.reversed) {
      try {
        await _uploadPictures(s);
        if (!await _write(s)) {
          failedSheet = s;
          break;
        }
      } catch (e) {
        failedSheet = s;
        saveError = e;
        break;
      }
      _states[s].saved = true;
      saveDone++;
      _changed();
    }
    saving = false;
    _changed();
    return savedCodes;
  }

  /// Sends the pictures that have no address yet. One that was sent keeps
  /// its address, also when another one fails.
  Future<void> _uploadPictures(int s) async {
    final waiting = [
      for (final (q, question) in _sheets[s].questions.indexed)
        if (question.picture != null && question.item.question.imageUrl.isEmpty)
          q,
    ];
    var next = 0;
    Object? error;
    StackTrace? stack;
    Future<void> sendOneByOne() async {
      while (error == null && next < waiting.length) {
        final q = waiting[next++];
        try {
          final url = await _source.uploadPicture(
              _question(s, q).picture!, '${_sheets[s].code}_${q + 1}.jpg');
          final question = _question(s, q);
          _put(
            s,
            q,
            question.copyWith(
              item: question.item.copyWith(
                  question: question.item.question.copyWith(imageUrl: url)),
            ),
          );
        } catch (e, st) {
          error ??= e;
          stack ??= st;
        }
      }
    }

    await Future.wait([for (var i = 0; i < uploadsAtOnce; i++) sendOneByOne()]);
    if (error != null) Error.throwWithStackTrace(error!, stack!);
  }

  /// Looks again at what is in the bank (someone may have assigned the
  /// worksheet since), then writes. False = in use now, nothing written.
  Future<bool> _write(int s) async {
    final sheet = _sheets[s];
    final ids = (await _source.inBank([sheet.code]))[sheet.code] ?? const [];
    if (ids.isNotEmpty) {
      final usage = await _source.usage(sheet.code, ids);
      _setUsage(_states[s], ids, usage);
      if (!usage.isEmpty) return false;
    }
    await _source.saveSheet([
      for (final (i, q) in sheet.questions.indexed)
        // Code, title and place are what the next reading of the same book
        // finds this worksheet by.
        q.item.copyWith(
          ownerId: ownerId,
          level: _level,
          sheetCode: sheet.code,
          sheetTitle: sheet.title,
          sheetIndex: i,
        ),
    ], ids);
    return true;
  }
}
