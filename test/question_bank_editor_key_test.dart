// Owner 2026-12-22: a question saved without its answer keeps that flag when
// the editor is saved for something else, unless the admin says it is right.
// ignore_for_file: subtype_of_sealed_class
import 'package:chinese_tracker/features/question_bank/question_bank_draft.dart';
import 'package:chinese_tracker/features/question_bank/question_bank_editor.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/models/question_bank_item.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Keeps what is written with `collection().doc().update()`.
class _Db extends Fake implements FirebaseFirestore {
  final updates = <Map<Object, Object?>>[];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this);
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db);
  final _Db db;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => _Doc(db);
}

class _Doc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.db);
  final _Db db;

  @override
  Future<void> update(Map<Object, Object?> data) async => db.updates.add(data);
}

QuestionBankItem _order({bool keyMissing = true}) => QuestionBankItem(
      id: 'w',
      ownerId: 'o',
      type: ExerciseType.composeSentences,
      question: const ExerciseQuestion(
          prompt: '', segments: ['去', '我', '北京', '明天']),
      level: 'HSK 4',
      sheetCode: 'H4',
      keyMissing: keyMissing,
    );

const _choice = QuestionBankItem(
  id: 'c',
  ownerId: 'o',
  type: ExerciseType.multipleChoice,
  question: ExerciseQuestion(prompt: 'q', options: ['好', '坏']),
  level: 'HSK 4',
  keyMissing: true,
);

void main() {
  const question = 'Is this the right answer?';

  Future<_Db> open(WidgetTester tester, QuestionBankItem item) async {
    tester.view
      ..physicalSize = const Size(900, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = _Db();
    await tester.pumpWidget(Provider<FirestoreService>.value(
      value: FirestoreService(firestore: db),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showQuestionBankEditor(context, ownerId: 'o', existing: item),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return db;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('"Not yet" saves the rest and keeps the question unanswered',
      (tester) async {
    final db = await open(tester, _order());
    await save(tester);
    expect(find.text(question), findsOneWidget);
    expect(find.text('Order: 去 / 我 / 北京 / 明天'), findsOneWidget);
    expect(db.updates, isEmpty);
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    expect(db.updates.single['keyMissing'], isTrue);
    expect(find.byType(QuestionBankEditorSheet), findsNothing);
  });

  testWidgets('"Yes" makes it the answer', (tester) async {
    final db = await open(tester, _choice);
    await save(tester);
    await tester.tap(find.text('Yes, it is right'));
    await tester.pumpAndSettle();
    expect(db.updates.single['keyMissing'], isA<FieldValue>());
  });

  testWidgets('closing the question saves nothing', (tester) async {
    final db = await open(tester, _order());
    await save(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text(question), findsNothing);
    expect(find.byType(QuestionBankEditorSheet), findsOneWidget);
    expect(db.updates, isEmpty);
  });

  testWidgets('a new order, or a question with its answer, is not asked about',
      (tester) async {
    var db = await open(tester, _order());
    await tester.enterText(
        find.byWidgetPredicate((w) =>
            w is TextField && w.controller?.text == '去\n我\n北京\n明天'),
        '我\n明天\n去\n北京');
    await save(tester);
    expect(db.updates.single['keyMissing'], isA<FieldValue>());

    db = await open(tester, _order(keyMissing: false));
    await save(tester);
    expect(db.updates, hasLength(1));
  });

  test('another right choice is a new answer; a new choice type is not', () {
    final d = QuestionBankDraft.fromItem(_choice)..correctIndex = 1;
    expect(QuestionBankDraft.answerUntouched(_choice, d.type, d.toQuestion()),
        isFalse);
    d
      ..correctIndex = 0
      ..changeType(ExerciseType.listening);
    expect(QuestionBankDraft.answerUntouched(_choice, d.type, d.toQuestion()),
        isTrue);
  });
}
