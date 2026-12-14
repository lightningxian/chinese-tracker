import 'package:chinese_tracker/core/widgets/app_data_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-14: "action bar is getting cut". The Vouchers columns.
void main() {
  Widget page(double width) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: AppDataTable<int>(
                rows: const [1],
                mobileCardBuilder: (_) => const Text('card'),
                columns: [
                  for (final (id, w) in const [
                    ('code', null), ('student', null), ('package', 110.0), //
                    ('remaining', 120.0), ('deadline', 130.0), ('status', 120.0),
                    ('payment', 150.0),
                  ])
                    AppTableColumn<int>(id: id, label: id, width: w, cell: (_) => Text(id)),
                  AppTableColumn<int>(
                    id: 'actions',
                    label: 'actions',
                    width: 140,
                    alignment: Alignment.centerRight,
                    cell: (_) => const SizedBox(key: Key('buttons'), width: 126, height: 36),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  for (final width in [1000.0, 1240.0, 1400.0]) {
    testWidgets('at $width px the buttons are fully inside the page', (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(page(width));
      expect(tester.getRect(find.byKey(const Key('buttons'))).right, lessThanOrEqualTo(width));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('too narrow even then: cards, nothing is cut', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(870));
    expect(find.text('card'), findsOneWidget);
    expect(find.byKey(const Key('buttons')), findsNothing);
  });
}
