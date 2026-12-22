// ignore_for_file: subtype_of_sealed_class
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_category.dart';
import 'package:chinese_tracker/models/exercise_skill_category.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/package_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

QuestionBankItem _item(
  String id, {
  String? sheet,
  int? index,
  int? paperNumber,
  bool keyMissing = false,
  bool listening = false,
  String? recording,
  String clip = '',
}) =>
    QuestionBankItem(
      id: id,
      ownerId: 'o',
      type: ExerciseType.multipleChoice,
      question: ExerciseQuestion(prompt: 'prompt $id', options: const ['A', 'B'], audioUrl: clip),
      skillCategory: listening
          ? ExerciseSkillCategory.listening
          : ExerciseSkillCategory.reading,
      category: ExerciseCategory.standardCourse,
      sheetCode: sheet,
      sheetIndex: index,
      paperNumber: paperNumber,
      keyMissing: keyMissing,
      sectionAudioUrl: recording,
    );

BankSheetRow _row(String key, {int? missing = 0, bool recording = false}) =>
    BankSheetRow(
      id: key,
      key: key,
      itemId: null,
      itemIds: const [],
      title: key,
      type: ExerciseType.multipleChoice,
      category: ExerciseCategory.standardCourse,
      level: null,
      count: 2,
      usageCount: 0,
      missingRecording: recording,
      missingAnswers: missing,
      creators: const [],
    );

class _Doc extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Doc(this._data);
  final Map<String, dynamic> _data;

  @override
  String get id => 'row';
  @override
  Map<String, dynamic>? data() => _data;
}

class _Source implements PackageCheckSource {
  _Source({this.rows = const [], this.sheets = const {}, this.items = const []});

  final List<BankSheetRow> rows;
  final Map<String, List<QuestionBankItem>> sheets;
  final List<QuestionBankItem> items;
  final read = <String>[];

  @override
  Future<Map<String, BankSheetRow>> sheetRows(List<String> codes) async =>
      {for (final r in rows) if (codes.contains(r.key)) r.key!: r};

  @override
  Future<List<QuestionBankItem>> sheetQuestions(String code) async {
    read.add(code);
    return sheets[code] ?? const [];
  }

  @override
  Future<List<QuestionBankItem>> bankItems(List<String> ids) async =>
      [for (final i in items) if (ids.contains(i.id)) i];
}

void main() {
  test('a complete worksheet is answered by its list row alone', () async {
    final src = _Source(rows: [_row('S1')]);
    expect(await packageProblems(bankSheets: ['S1'], bankQuestionIds: [], source: src), isEmpty);
    expect(src.read, isEmpty);
  });

  test('problems name the sheet and the printed numbers, in package order', () async {
    final src = _Source(
      rows: [_row('S1', recording: true), _row('S2', missing: 1)],
      sheets: {
        'S1': [_item('a', sheet: 'S1', index: 0, listening: true)],
        'S2': [
          _item('c', sheet: 'S2', index: 1, paperNumber: 12, keyMissing: true),
          _item('b', sheet: 'S2', index: 0, paperNumber: 11),
        ],
        // No list row yet: the questions decide.
        'S3': [_item('d', sheet: 'S3', index: 0, keyMissing: true)],
      },
    );
    final p = await packageProblems(
        bankSheets: ['S2', 'S1', 'S3'], bankQuestionIds: [], source: src);
    expect([for (final x in p) x.label], ['S2', 'S1', 'S3']);
    expect(p[0].missingAnswers, [12]);
    expect(p[0].missingRecording, isFalse);
    expect(p[1].missingAnswers, isEmpty);
    expect(p[1].missingRecording, isTrue);
    expect(p[2].missingAnswers, [1]);
  });

  test('a stale list row does not block a worksheet that is fixed', () async {
    final src = _Source(
      rows: [_row('S1', missing: 1)],
      sheets: {'S1': [_item('a', sheet: 'S1', index: 0)]},
    );
    expect(await packageProblems(bankSheets: ['S1'], bankQuestionIds: [], source: src), isEmpty);
  });

  test('a row that does not know its missing answers has its questions read',
      () async {
    final src = _Source(
      rows: [_row('S1', missing: null), _row('S2', missing: null)],
      sheets: {
        'S1': [_item('a', sheet: 'S1', index: 0, keyMissing: true)],
        'S2': [_item('b', sheet: 'S2', index: 0)],
      },
    );
    final p = await packageProblems(
        bankSheets: ['S1', 'S2'], bankQuestionIds: [], source: src);
    expect(src.read, ['S1', 'S2']);
    expect(p.single.sheetCode, 'S1');
    expect(p.single.missingAnswers, [1]);
  });

  test('a row written before the count has no number, not 0', () {
    expect(BankSheetRow.fromFirestore(_Doc({'key': 'S1'})).missingAnswers, isNull);
    expect(
        BankSheetRow.fromFirestore(_Doc({'key': 'S1', 'missingAnswers': 0}))
            .missingAnswers,
        0);
  });

  test('listening questions with their own recordings need no other', () async {
    _Source source({required String second}) => _Source(
          rows: [_row('S1', recording: true)],
          sheets: {
            'S1': [
              _item('a', sheet: 'S1', index: 0, listening: true, clip: 'https://a'),
              _item('b', sheet: 'S1', index: 1, listening: true, clip: second),
              _item('c', sheet: 'S1', index: 2),
            ],
          },
        );
    Future<List<PackageProblem>> check(_Source src) => packageProblems(
        bankSheets: ['S1'], bankQuestionIds: [], source: src);
    expect(await check(source(second: 'https://b')), isEmpty);
    expect((await check(source(second: ''))).single.missingRecording, isTrue);
  });

  test('single questions: missing answer, missing recording, deleted ones', () async {
    final src = _Source(items: [
      _item('ok'),
      _item('noKey', keyMissing: true),
      _item('noAudio', sheet: 'S9', listening: true),
      _item('audio', sheet: 'S9', listening: true, recording: 'https://a'),
    ]);
    final p = await packageProblems(
      bankSheets: [],
      bankQuestionIds: ['ok', 'noAudio', 'gone', 'noKey', 'audio'],
      source: src,
    );
    expect([for (final x in p) x.questionId], ['noAudio', 'noKey']);
    expect(p[0].missingRecording, isTrue);
    expect(p[0].sheetCode, 'S9');
    expect(p[1].missingAnswers, [1]);
    expect(p[1].label, 'prompt noKey');
    expect(p[1].isSheet, isFalse);
  });

  test('an empty package reads nothing', () async {
    expect(await packageProblems(bankSheets: [], bankQuestionIds: []), isEmpty);
  });
}
