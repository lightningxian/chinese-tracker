// Owner 2026-12-22: the dashboard's "Active this week" is counted by the
// server with the query of the list it opens (Quiz and My mistakes count).
import 'dart:async';
import 'dart:io';

import 'package:chinese_tracker/core/refresh/app_refresh.dart';
import 'package:chinese_tracker/features/teacher/widgets/active_this_week_card.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('waits, shows the count, reads again on Refresh',
      (tester) async {
    final first = Completer<int?>();
    final answers = [first.future, Future.value(7), Future<int?>.value()];
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ActiveThisWeekCard(
          count: () => answers.removeAt(0),
          onTap: () => tapped++,
        ),
      ),
    ));
    expect(find.text('…'), findsOneWidget);
    expect(find.text('0'), findsNothing);

    first.complete(6);
    await tester.pumpAndSettle();
    expect(find.text('6'), findsOneWidget);
    await tester.tap(find.text('6'));
    expect(tapped, 1);

    AppRefresh.run();
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);

    // Could not be read: a dash, never 0.
    AppRefresh.run();
    await tester.pumpAndSettle();
    expect(find.text('—'), findsOneWidget);
  });

  test('the tile and its list use one query', () {
    String read(String path) => File(path).readAsStringSync();
    expect(read('lib/features/teacher/teacher_dashboard_tab.dart'),
        allOf(contains('activeThisWeekCount'),
            isNot(contains('countActiveThisWeek'))));
    expect(
        read('lib/features/teacher/teacher_dashboard_stat_detail_screen.dart'),
        contains('activeThisWeekSource'));
    final service = read('lib/services/list_pages_service.dart');
    expect('_activeThisWeek.count()'.allMatches(service), hasLength(1));
    expect(RegExp(r'FirestorePageSource\(\s*_activeThisWeek,').hasMatch(service),
        isTrue);
  });
}
