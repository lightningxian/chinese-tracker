import 'dart:async';

import 'package:chinese_tracker/core/widgets/live_values.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-01 (faster dashboards): LiveValues opens every stream at
/// once, keeps the newest value of each, and never reopens them on redraw.
void main() {
  testWidgets('opens all streams at once, keeps values, shows errors as empty',
      (tester) async {
    final students = StreamController<List<String>>();
    final results = StreamController<List<int>>();
    final broken = StreamController<List<int>>();
    var opened = 0;
    var builds = 0;

    Widget app(String key) => MaterialApp(
          home: LiveValues(
            key: ValueKey(key),
            streams: {
              'students': () {
                opened++;
                return students.stream;
              },
              'results': () {
                opened++;
                return results.stream;
              },
              'broken': () {
                opened++;
                return broken.stream;
              },
            },
            builder: (context, live) {
              builds++;
              if (!live.has('students')) return const Text('loading');
              final s = live.get<List<String>>('students', const []);
              final r = live.get<List<int>>('results', const []);
              final b = live.get<List<int>>('broken', const [-1]);
              return Text('s=${s.length} r=${r.length} b=${b.length} '
                  'hasB=${live.has('broken')}');
            },
          ),
        );

    await tester.pumpWidget(app('a'));
    // All three opened together, before any value arrived.
    expect(opened, 3);
    expect(find.text('loading'), findsOneWidget);

    // A later list arriving first is kept, the page still waits for students.
    results.add([1, 2]);
    await tester.pump();
    await tester.pump();
    expect(find.text('loading'), findsOneWidget);

    students.add(['A', 'B', 'C']);
    await tester.pump();
    await tester.pump();
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .toList();
    expect(shown, contains('s=3 r=2 b=1 hasB=false'));

    // An error shows as the fallback instead of waiting forever.
    broken.addError(Exception('denied'));
    await tester.pump();
    await tester.pump();
    expect(find.text('s=3 r=2 b=1 hasB=true'), findsOneWidget);

    // Redraws with the same key do not reopen anything.
    final before = builds;
    await tester.pumpWidget(app('a'));
    await tester.pump();
    await tester.pump();
    expect(opened, 3);
    expect(builds, greaterThan(before));

    // New values replace old ones.
    results.add([1, 2, 3, 4]);
    await tester.pump();
    await tester.pump();
    expect(find.text('s=3 r=4 b=1 hasB=true'), findsOneWidget);

    // Removing the widget cancels the listeners.
    await tester.pumpWidget(const SizedBox());
    expect(students.hasListener, isFalse);
    expect(results.hasListener, isFalse);

    // Not awaited: a controller whose listener was cancelled never finishes
    // its close in the test clock.
    unawaited(students.close());
    unawaited(results.close());
    unawaited(broken.close());
  });
}
