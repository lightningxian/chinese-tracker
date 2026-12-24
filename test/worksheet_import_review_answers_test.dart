import 'package:chinese_tracker/features/question_bank/question_bank_import_review.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_import_utils.dart';
import 'package:chinese_tracker/features/teacher/worksheet_import_review_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// 2026-12-24: the two review screens never show A as the answer of a choice
// question whose answer was not read.
void main() {
  const matching = 'LATIHAN SOAL HSK 3\nA. 我坐地铁去公司。\nB. 他是我弟弟。\n'
      'C. 好的，谢谢你。\n1. 你怎么去上班？（ ）\n2. 那个人是谁？（B）\n';
  const choices = '1. 他想喝什么？\nA. 茶\nB. 水 *\nC. 牛奶\n'
      '2. 书在哪儿？\nA. 桌子上\nB. 椅子上\nC. 床上\n';

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      // The test font is wider than the app's: small, so the dropdowns fit.
      theme: ThemeData(
          textTheme: const TextTheme(titleMedium: TextStyle(fontSize: 8))),
      home: screen,
    ));
    await tester.pump();
  }

  testWidgets('scan review: matching', (tester) async {
    await open(
        tester, const WorksheetImportReviewScreen(extractedText: matching));
    expect(find.textContaining('→ No answer yet'), findsOneWidget);
    expect(find.textContaining('→ B'), findsOneWidget);
    expect(find.textContaining('→ A'), findsNothing);
    expect(find.text('1 question has no answer yet'), findsOneWidget);
  });

  testWidgets('scan review: multiple choice', (tester) async {
    await open(
        tester, const WorksheetImportReviewScreen(extractedText: choices));
    expect(find.textContaining('床上   No answer yet', findRichText: true),
        findsOneWidget);
    expect(find.textContaining('牛奶   No answer yet', findRichText: true),
        findsNothing);
    expect(find.textContaining('set to A'), findsNothing);
  });

  testWidgets('bank review: pasted questions', (tester) async {
    await open(
      tester,
      QuestionBankImportReviewScreen(
        summary: '',
        items: [
          ...QuestionBankImportUtils.fromPasteText(
              text: choices, ownerId: 'o'),
          ...QuestionBankImportUtils.fromPasteText(
              text: matching, ownerId: 'o', type: ExerciseType.matching),
        ],
      ),
    );
    expect(find.text('A. 茶   ✓ B. 水   C. 牛奶'), findsOneWidget);
    expect(find.text('A. 桌子上   B. 椅子上   C. 床上   No answer yet'),
        findsOneWidget);
    expect(find.text('No answer yet'), findsOneWidget);
    expect(find.textContaining('✓ A.'), findsNothing);
  });
}
