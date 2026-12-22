import 'dart:async';

import 'package:chinese_tracker/features/question_bank/explanations_page.dart';
import 'package:chinese_tracker/features/question_bank/explanations_view_model.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-22: the Explanations page of a worksheet.
class _FakeSource implements ExplanationsSource {
  final out = StreamController<List<QuestionBankItem>>.broadcast();
  final saves = <Map<String, String>>[];
  bool fail = false;

  @override
  Stream<List<QuestionBankItem>> watchSheet(String key) => out.stream;

  @override
  Future<void> save(Map<String, String> byId) async {
    if (fail) throw StateError('offline');
    saves.add(byId);
  }
}

QuestionBankItem _item(int n, {String explanation = '', String? prompt, int? paper}) =>
    QuestionBankItem(
      id: 'q$n',
      ownerId: 'o',
      type: ExerciseType.multipleChoice,
      question: ExerciseQuestion(
          prompt: prompt ?? 'Question $n',
          options: const ['好', '坏'],
          explanation: explanation),
      sheetCode: 'S1',
      sheetIndex: n,
      paperNumber: paper,
    );

void main() {
  late _FakeSource source;
  late ExplanationsViewModel vm;

  setUp(() {
    source = _FakeSource();
    vm = ExplanationsViewModel(source, 'S1');
  });
  tearDown(() => vm.dispose());

  Future<void> load(List<QuestionBankItem> items) async {
    source.out.add(items);
    await Future<void>.delayed(Duration.zero);
  }

  group('paste', () {
    test('reads one line per number, with its following lines', () {
      expect(
        ExplanationsViewModel.parse('intro\n'
            '1. because 把\n'
            '2、second\n'
            '  more on 2\n'
            '\n'
            '(12) twelve\n'
            '13 no stop\n'
            '3.5 kg is a weight\n'),
        {
          1: 'because 把',
          2: 'second\nmore on 2',
          12: 'twelve',
          13: 'no stop\n3.5 kg is a weight',
        },
      );
    });

    test('fills the boxes by the printed number and names the unknown ones', () async {
      await load([_item(1, paper: 68), _item(2, paper: 71, explanation: 'old')]);
      final r = vm.paste('68. a\n70. b\n71. c');
      expect(r.filled, [68, 71]);
      expect(r.unknown, [70]);
      expect(vm.changes, {'q1': 'a', 'q2': 'c'});
      expect(source.saves, isEmpty);
    });
  });

  test('counts, saves only what changed, and keeps the text on an error', () async {
    expect(vm.loading, isTrue);
    await load([_item(1, explanation: 'x'), _item(2), _item(3, explanation: 'z')]);
    expect(vm.sheet!.explanationCount, 2);
    expect(vm.dirty, isFalse);
    vm.setText(vm.items[1], '  new ');
    vm.setText(vm.items[2], '');
    vm.setText(vm.items[0], 'x ');
    expect(vm.changes, {'q2': 'new', 'q3': ''});
    expect(vm.done, 2);

    source.fail = true;
    await expectLater(vm.save(), throwsStateError);
    expect(vm.changes, {'q2': 'new', 'q3': ''});
    expect(vm.saving, isFalse);

    source.fail = false;
    expect(await vm.save(), 2);
    expect(source.saves.single, {'q2': 'new', 'q3': ''});
    expect(vm.dirty, isFalse);
    expect(vm.sheet!.explanationCount, 2);
  });

  test('a live change keeps what is typed', () async {
    await load([_item(1), _item(2)]);
    vm.setText(vm.items[0], 'mine');
    await load([_item(1), _item(2, explanation: 'theirs')]);
    expect(vm.textOf(vm.items[0]), 'mine');
    expect(vm.textOf(vm.items[1]), 'theirs');
    expect(vm.changes, {'q1': 'mine'});
  });

  test('a reading text is shown on the first question of its group only', () {
    const story = '小明每天早上六点起床，然后去公园跑步。';
    final sheet = QuestionBankSheet(key: 'S1', items: [
      _item(1, prompt: '$story\n\nfirst?'),
      _item(2, prompt: '$story\n\nsecond?'),
      _item(3, prompt: 'other'),
    ]);
    expect(ExplanationsView.promptAt(sheet, 0), '$story\n\nfirst?');
    expect(ExplanationsView.promptAt(sheet, 1), 'second?');
    expect(ExplanationsView.promptAt(sheet, 2), 'other');
  });

  Future<void> pump(WidgetTester tester, {required bool canEdit}) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ExplanationsView(viewModel: vm, canEdit: (_) => canEdit),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    source.out.add([_item(1, explanation: 'kept'), _item(2)]);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('paste, check, save', (tester) async {
    await pump(tester, canEdit: true);
    expect(find.text('Explanations 1 / 2'), findsOneWidget);
    await tester.tap(find.text('Paste many'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2. because');
    await tester.tap(find.text('Fill in'));
    await tester.pumpAndSettle();
    expect(find.text('because'), findsOneWidget);
    expect(find.text('Explanations 2 / 2'), findsOneWidget);
    await tester.tap(find.text('Save (1)'));
    await tester.pumpAndSettle();
    expect(source.saves.single, {'q2': 'because'});
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('another teacher only reads', (tester) async {
    await pump(tester, canEdit: false);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Paste many'), findsNothing);
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('a failed load says so and can be tried again', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ExplanationsView(viewModel: vm, canEdit: (_) => true),
    ));
    source.out.addError(StateError('no'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Try again'));
    source.out.add([_item(1)]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Explanations 0 / 1'), findsOneWidget);
  });
}
