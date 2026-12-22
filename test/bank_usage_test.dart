import 'package:chinese_tracker/features/question_bank/bank_delete.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_bulk_import.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_id.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/bank_usage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-22: exercises read the bank live, so a worksheet that is
// still used is not deleted.
class _FakeSource implements BankUsageSource {
  _FakeSource({this.bySheet = const {}, this.byQuestion = const {}, this.codes = const {}});
  final Map<String, List<BankUser>> bySheet;
  final Map<String, List<BankUser>> byQuestion;
  final Map<String, List<BankUser>> codes;

  static List<BankUser> _all(Map<String, List<BankUser>> from, List<String> keys) =>
      [for (final k in keys) ...?from[k]];

  @override
  Future<List<BankUser>> exercisesWithSheets(List<String> codes) async =>
      _all(bySheet, codes);
  @override
  Future<List<BankUser>> exercisesWithQuestions(List<String> ids) async =>
      _all(byQuestion, ids);
  @override
  Future<List<BankUser>> testCodesOfSheets(List<String> sheets) async =>
      _all(codes, sheets);
}

void main() {
  const homework = BankUser(id: 'e1', name: 'Week 3 homework');
  const mixed = BankUser(id: 'e2', name: 'A mixed one');
  const code = BankUser(id: 'H3', name: 'H3DEMO1');

  test('names every exercise and test code once', () async {
    final usage = await bankUsage(
      sheets: ['S1', 'S1', ''],
      questionIds: ['q1', 'q2'],
      source: _FakeSource(
        bySheet: {'S1': [homework]},
        byQuestion: {'q1': [homework, mixed], 'q2': [mixed]},
        codes: {'S1': [code]},
      ),
    );
    expect([for (final e in usage.exercises) e.name], ['A mixed one', 'Week 3 homework']);
    expect([for (final c in usage.testCodes) c.name], ['H3DEMO1']);
    expect(usage.names, 'A mixed one, Week 3 homework, H3DEMO1');
  });

  test('nothing uses it', () async {
    expect((await bankUsage(sheets: ['S1'], questionIds: ['q1'], source: _FakeSource())).isEmpty,
        isTrue);
    expect((await bankUsage()).isEmpty, isTrue);
  });

  testWidgets('the dialog lists them', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: BankInUseDialog(
            usage: BankUsage(exercises: [homework, mixed], testCodes: [code])),
      ),
    ));
    await tester.pump();
    for (final text in ['2 exercises', 'Week 3 homework', 'A mixed one', '1 test code', 'H3DEMO1']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  Future<(List<List<String>>, bool? Function())> askDelete(
      WidgetTester tester, BankUsageSource source) async {
    final deleted = <List<String>>[];
    bool? result;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await deleteFromBank(
              context,
              title: 'Delete S1?',
              body: 'body',
              sheets: ['S1'],
              questionIds: ['q1', 'q2'],
              source: source,
              delete: (ids) async => deleted.add(ids),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return (deleted, () => result);
  }

  testWidgets('a used worksheet is refused, never asked about', (tester) async {
    final (deleted, result) =
        await askDelete(tester, _FakeSource(codes: {'S1': [code]}));
    expect(find.text('H3DEMO1'), findsOneWidget);
    expect(find.text('Delete S1?'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(result(), isFalse);
    expect(deleted, isEmpty);
  });

  testWidgets('a free worksheet is deleted only after a yes', (tester) async {
    final (deleted, result) = await askDelete(tester, _FakeSource());
    expect(find.text('Delete S1?'), findsOneWidget);
    expect(deleted, isEmpty);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(result(), isTrue);
    expect(deleted, [
      ['q1', 'q2']
    ]);
  });

  // A scan of a worksheet that is already in the bank: "Replace it" deletes
  // the old questions, so it is refused while anything uses the sheet.
  for (final (what, source) in [
    ('exercise', _FakeSource(bySheet: {'S1': [homework]})),
    ('test code', _FakeSource(codes: {'S1': [code]})),
    ('single question', _FakeSource(byQuestion: {'old1': [homework]})),
  ]) {
    testWidgets('a worksheet in use is not replaced ($what)', (tester) async {
      // The test font is twice as wide as the real one.
      tester.platformDispatcher.textScaleFactorTestValue = 0.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      QuestionBankItem item(String id) => QuestionBankItem(
            id: id,
            ownerId: 'o',
            type: ExerciseType.multipleChoice,
            question: const ExerciseQuestion(prompt: 'q', options: ['A', 'B']),
            level: 'HSK 1',
            sheetCode: 'S1',
          );
      var done = false;
      List<QuestionBankItem>? written;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              // No FirestoreService here: a delete or a write would fail.
              onPressed: () async {
                written = await confirmAndInsertQuestionBankItems(
                  context,
                  ownerId: 'o',
                  items: [item('')],
                  existingBank: [item('old1')],
                  usageSource: source,
                );
                done = true;
              },
              child: const Text('go'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Replace it'), findsOneWidget);
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(written, isNull);
      final name = what == 'test code' ? 'H3DEMO1' : 'Week 3 homework';
      expect(find.textContaining('still used in: $name'), findsOneWidget);
    });
  }

  test('the delete texts no longer promise copies', () {
    for (final l in <AppLocalizations>[AppLocalizationsEn(), AppLocalizationsId()]) {
      for (final text in [
        l.bankDeleteBulkBody('3'),
        l.bankSheetDeleteSheetBody('3'),
        l.bankSheetRemoveQuestionBody,
      ]) {
        expect(text, isNot(anyOf(contains('cop'), contains('salinan'))));
      }
    }
  });
}
