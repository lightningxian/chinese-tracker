import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../core/session/active_firebase.dart';
import '../models/question_bank_item.dart';
import 'firestore_service.dart';
import 'list_pages_service.dart';

/// Why a package may not go to students yet: one worksheet, or one single
/// question, that still needs answers or its listening recording.
class PackageProblem {
  const PackageProblem({
    this.sheetCode = '',
    this.questionId = '',
    this.questionLabel = '',
    this.missingAnswers = const [],
    this.missingRecording = false,
  });

  /// The worksheet's code (`QuestionBankItem.sheetKey`); for a single
  /// question the worksheet it comes from. Empty for a stand-alone question.
  final String sheetCode;

  /// Set for a question added on its own, with its text as the label.
  final String questionId;
  final String questionLabel;

  /// Question numbers as the worksheet shows them (the printed ones when it
  /// has them); `[1]` for a single question.
  final List<int> missingAnswers;
  final bool missingRecording;

  bool get isSheet => questionId.isEmpty;

  /// What to call it: the sheet code, or the question's text.
  String get label => isSheet ? sheetCode : questionLabel;
}

/// Where [packageProblems] reads the bank. The app uses
/// [FirestorePackageCheckSource]; tests pass a fake.
abstract class PackageCheckSource {
  /// The list rows (`bank_sheets`) of these worksheets by code; a sheet
  /// without a row is left out.
  Future<Map<String, BankSheetRow>> sheetRows(List<String> codes);

  /// All questions of one worksheet.
  Future<List<QuestionBankItem>> sheetQuestions(String code);

  /// Single questions by id; deleted ones are left out.
  Future<List<QuestionBankItem>> bankItems(List<String> ids);
}

class FirestorePackageCheckSource implements PackageCheckSource {
  FirestorePackageCheckSource({
    FirebaseFirestore? firestore,
    FirestoreService? service,
  })  : _db = firestore ?? ActiveFirebase.firestore,
        _pages = ListPagesService(service ?? FirestoreService());

  final FirebaseFirestore _db;
  final ListPagesService _pages;

  @override
  Future<Map<String, BankSheetRow>> sheetRows(List<String> codes) async {
    final snaps = await _inChunks(
        codes,
        (part) => _db
            .collection(ListPagesService.bankSheetsCollection)
            .where('key', whereIn: part)
            .get());
    return {
      for (final snap in snaps)
        for (final d in snap.docs)
          if (BankSheetRow.fromFirestore(d) case final row
              when row.key != null)
            row.key!: row,
    };
  }

  @override
  Future<List<QuestionBankItem>> sheetQuestions(String code) =>
      _pages.sheetQuestions(code);

  @override
  Future<List<QuestionBankItem>> bankItems(List<String> ids) async {
    final snaps = await _inChunks(
        ids,
        (part) => _db
            .collection(AppConstants.questionBankCollection)
            .where(FieldPath.documentId, whereIn: part)
            .get());
    return [
      for (final snap in snaps)
        for (final d in snap.docs) QuestionBankItem.fromFirestore(d),
    ];
  }

  static Future<List<T>> _inChunks<T>(
          List<String> all, Future<T> Function(List<String> part) read) =>
      Future.wait([
        for (var i = 0; i < all.length; i += 30)
          read(all.skip(i).take(30).toList()),
      ]);
}

/// The worksheets and questions of a package that students cannot sit yet,
/// in package order; empty = ready. The list row answers for a worksheet
/// that is complete; a worksheet with something missing, without a row, or
/// whose row does not know its missing answers has its questions read.
Future<List<PackageProblem>> packageProblems({
  required List<String> bankSheets,
  required List<String> bankQuestionIds,
  PackageCheckSource? source,
}) async {
  final codes = bankSheets.where((c) => c.isNotEmpty).toSet().toList();
  final ids = bankQuestionIds.where((c) => c.isNotEmpty).toSet().toList();
  if (codes.isEmpty && ids.isEmpty) return const [];
  final src = source ?? FirestorePackageCheckSource();
  final rows = codes.isEmpty
      ? const <String, BankSheetRow>{}
      : await src.sheetRows(codes);

  Future<PackageProblem?> checkSheet(String code) async {
    final row = rows[code];
    if (row != null && row.missingAnswers == 0 && !row.missingRecording) {
      return null;
    }
    final sheet = QuestionBankSheet.group(await src.sheetQuestions(code))
        .where((s) => s.key == code)
        .firstOrNull;
    if (sheet == null) return null;
    final missing = sheet.missingAnswerNumbers;
    if (missing.isEmpty && !sheet.missingRecording) return null;
    return PackageProblem(
      sheetCode: code,
      missingAnswers: missing,
      missingRecording: sheet.missingRecording,
    );
  }

  final sheets = await Future.wait(codes.map(checkSheet));
  final items = {
    if (ids.isNotEmpty)
      for (final item in await src.bankItems(ids)) item.id: item,
  };
  return [
    ...sheets.nonNulls,
    for (final id in ids)
      if (items[id] case final item?)
        if (item.needsAnswer || _needsRecording(item))
          PackageProblem(
            sheetCode: item.sheetKey ?? '',
            questionId: id,
            questionLabel: item.displayText,
            missingAnswers: [if (item.needsAnswer) 1],
            missingRecording: _needsRecording(item),
          ),
  ];
}

/// A listening question of an HSK or Standard Course worksheet, added on
/// its own, with no recording to play.
bool _needsRecording(QuestionBankItem item) =>
    item.sheetKey != null &&
    item.category.needsRecording &&
    item.isListening &&
    (item.sectionAudioUrl ?? '').isEmpty &&
    item.question.audioUrl.isEmpty;
