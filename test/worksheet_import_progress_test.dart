import 'package:chinese_tracker/features/teacher/widgets/worksheet_import_progress_dialog.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/worksheet_import_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-21: the import window was spread over the whole screen.
void main() {
  testWidgets('the import window stays compact on a wide screen', (tester) async {
    tester.view.physicalSize = const Size(1800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final progress = ValueNotifier(
        WorksheetImportStage.reading(0.14, detail: 'Reading page 2 of 19'));
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WorksheetImportProgressDialog(fileName: 'H526202Z.pdf', progress: progress),
      ),
    ));
    expect(find.text('H526202Z.pdf'), findsOneWidget);
    expect(find.text('Reading page 2 of 19'), findsOneWidget);
    final card = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first;
    expect(tester.getSize(card).width, lessThan(520));
    expect(find.text('Detect questions'), findsOneWidget);
  });
}
