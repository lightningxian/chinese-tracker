import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../core/session/active_firebase.dart';
import 'test_service.dart';

/// An exercise or a test code that reads questions from the bank.
class BankUser {
  const BankUser({required this.id, required this.name});

  final String id;

  /// The exercise's title, or the test code.
  final String name;
}

/// Who still uses some worksheets or questions (owner 2026-12-22):
/// exercises and tests read the bank live, so what they use cannot be
/// deleted.
class BankUsage {
  const BankUsage({this.exercises = const [], this.testCodes = const []});

  final List<BankUser> exercises;
  final List<BankUser> testCodes;

  bool get isEmpty => exercises.isEmpty && testCodes.isEmpty;

  /// Titles and codes, for one line of text.
  String get names =>
      [for (final u in [...exercises, ...testCodes]) u.name].join(', ');
}

/// Where [bankUsage] looks. The app uses [FirestoreBankUsageSource]; tests
/// pass a fake. A source may return the same exercise more than once.
abstract class BankUsageSource {
  Future<List<BankUser>> exercisesWithSheets(List<String> codes);
  Future<List<BankUser>> exercisesWithQuestions(List<String> ids);

  /// Test codes of these worksheets; removed ones are left out.
  Future<List<BankUser>> testCodesOfSheets(List<String> codes);
}

class FirestoreBankUsageSource implements BankUsageSource {
  FirestoreBankUsageSource({FirebaseFirestore? firestore})
      : _db = firestore ?? ActiveFirebase.firestore;

  final FirebaseFirestore _db;

  @override
  Future<List<BankUser>> exercisesWithSheets(List<String> codes) =>
      _exercises('bankSheets', codes);

  @override
  Future<List<BankUser>> exercisesWithQuestions(List<String> ids) =>
      _exercises('bankQuestionIds', ids);

  Future<List<BankUser>> _exercises(String field, List<String> values) async => [
        for (final d in await _inChunks(
            values,
            (part) => _db
                .collection(AppConstants.exercisesCollection)
                .where(field, arrayContainsAny: part)))
          BankUser(id: d.id, name: _name(d.data()['title'], d.id)),
      ];

  @override
  Future<List<BankUser>> testCodesOfSheets(List<String> codes) async => [
        for (final d in await _inChunks(
            codes,
            (part) => _db
                .collection(TestService.codesCollection)
                .where('sheetKey', whereIn: part)))
          if (d.data()['removed'] != true)
            BankUser(id: d.id, name: _name(d.data()['code'], d.id)),
      ];

  static String _name(Object? value, String id) {
    final name = '${value ?? ''}'.trim();
    return name.isEmpty ? id : name;
  }

  /// Firestore takes at most 30 values in one query.
  static Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _inChunks(
    List<String> all,
    Query<Map<String, dynamic>> Function(List<String> part) query,
  ) async {
    final snaps = await Future.wait([
      for (var i = 0; i < all.length; i += 30)
        query(all.skip(i).take(30).toList()).get(),
    ]);
    return [for (final s in snaps) ...s.docs];
  }
}

/// The exercises (published or not) and test codes that use any of these
/// worksheets or questions, by name.
Future<BankUsage> bankUsage({
  Iterable<String> sheets = const [],
  Iterable<String> questionIds = const [],
  BankUsageSource? source,
}) async {
  final codes = sheets.where((s) => s.isNotEmpty).toSet().toList();
  final ids = questionIds.where((s) => s.isNotEmpty).toSet().toList();
  if (codes.isEmpty && ids.isEmpty) return const BankUsage();
  final src = source ?? FirestoreBankUsageSource();
  final r = await Future.wait([
    if (codes.isNotEmpty) src.exercisesWithSheets(codes),
    if (ids.isNotEmpty) src.exercisesWithQuestions(ids),
  ]);
  final tests =
      codes.isEmpty ? const <BankUser>[] : await src.testCodesOfSheets(codes);
  List<BankUser> unique(Iterable<BankUser> list) =>
      {for (final u in list) u.id: u}.values.toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return BankUsage(
    exercises: unique(r.expand((l) => l)),
    testCodes: unique(tests),
  );
}
