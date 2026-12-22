// Owner 2026-12-22: the Assign window (due dates, drafts, the check for
// missing answers), without Firebase.
import 'dart:async';

import 'package:chinese_tracker/features/teacher/exercise_assign_dialog.dart';
import 'package:chinese_tracker/features/teacher/exercise_assign_view_model.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_assignment.dart';
import 'package:chinese_tracker/services/package_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _ex({bool published = true}) => Exercise(
      id: 'e1',
      title: 'Lesson 4',
      instructions: '',
      teacherId: 't1',
      questions: const [],
      order: 0,
      level: 'HSK 1',
      isPublished: published,
      bankSheets: const ['SC1-04'],
    );

AppUser _student(String id, {String level = 'HSK 1'}) => AppUser(
      uid: id,
      email: '$id@x',
      name: 'Name $id',
      role: 'student',
      level: level,
    );

ExerciseAssignment _as(String student, {DateTime? due}) => ExerciseAssignment(
      id: 'e1_$student',
      exerciseId: 'e1',
      studentId: student,
      teacherId: 't1',
      // As stored: the end of the day.
      dueDate:
          due == null ? null : DateTime(due.year, due.month, due.day, 23, 59, 59),
    );

typedef _Save = ({
  Set<String> added,
  Set<String> dateChanged,
  Set<String> removed,
  DateTime? dueDate
});

class _Source implements ExerciseAssignSource {
  _Source(List<ExerciseAssignment> assigned, this.students) {
    assignments.add(assigned);
  }

  final assignments = StreamController<List<ExerciseAssignment>>();
  final List<AppUser> students;
  List<PackageProblem> problems = const [];
  final saves = <_Save>[];
  int published = 0;
  Object? failWith;

  @override
  Stream<List<ExerciseAssignment>> watchAssignments(String exerciseId) =>
      assignments.stream;

  @override
  Stream<List<AppUser>> watchStudents() => Stream.value(students);

  @override
  Future<List<PackageProblem>> problemsOf(Exercise exercise) async => problems;

  @override
  Future<void> publish(String exerciseId) async => published++;

  @override
  Future<void> save({
    required String exerciseId,
    required Set<String> added,
    required Set<String> dateChanged,
    required Set<String> removed,
    required DateTime? dueDate,
  }) async {
    if (failWith != null) throw failWith!;
    saves.add((
      added: added,
      dateChanged: dateChanged,
      removed: removed,
      dueDate: dueDate
    ));
  }
}

const _missing = [
  PackageProblem(sheetCode: 'SC1-04', missingAnswers: [12, 15])
];

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  final friday = DateTime(2030, 3, 1);
  final monday = DateTime(2030, 3, 4);
  final students = [for (final id in ['a', 'b', 'c', 'd']) _student(id)];

  Future<ExerciseAssignViewModel> open(_Source src, {Exercise? exercise}) async {
    final vm = ExerciseAssignViewModel(exercise: exercise ?? _ex(), source: src);
    addTearDown(vm.dispose);
    await _settle();
    return vm;
  }

  test('a new date goes to the assigned students still ticked', () async {
    final src = _Source(
        [_as('a', due: friday), _as('b', due: friday), _as('c', due: friday)],
        students);
    final vm = await open(src);
    expect(vm.dueDate, friday); // the present date is in the box
    vm
      ..setDueDate(monday)
      ..toggle('c', false)
      ..toggle('d', true);
    final o = (await vm.save())!;
    expect((o.added, o.datesChanged, o.removed), (1, 2, 1));
    expect(src.saves.single.added, {'d'});
    expect(src.saves.single.dateChanged, {'a', 'b'});
    expect(src.saves.single.removed, {'c'});
    expect(src.saves.single.dueDate, monday);
  });

  test('without a new date nobody\'s date changes', () async {
    final src = _Source([_as('a', due: friday)], students);
    final vm = await open(src);
    vm.toggle('b', true);
    await vm.save();
    expect(src.saves.single.dateChanged, isEmpty);
    // The new student gets the date shown in the box.
    expect(src.saves.single.dueDate, friday);
  });

  test('a new student does not get a due date that has passed', () async {
    final past = DateTime(2020, 3, 6);
    final src = _Source([_as('a', due: past)], students);
    final vm = await open(src);
    expect(vm.dueDate, past); // still shown: it is the date of the others
    vm.toggle('b', true);
    await vm.save();
    expect(src.saves.single.added, {'b'});
    expect(src.saves.single.dateChanged, isEmpty);
    expect(src.saves.single.dueDate, isNull);
    vm.setDueDate(friday); // a date chosen here goes to everyone
    await vm.save();
    expect(src.saves.last.dueDate, friday);
  });

  test('a due date of today is still given to new students', () async {
    final now = DateTime.now();
    final src = _Source([_as('a', due: now)], students);
    final vm = await open(src);
    vm.toggle('b', true);
    await vm.save();
    expect(src.saves.single.dueDate, DateTime(now.year, now.month, now.day));
  });

  test('different dates are left alone until one is chosen', () async {
    final src =
        _Source([_as('a', due: friday), _as('b')], students);
    final vm = await open(src);
    expect(vm.differentDates, isTrue);
    expect(vm.dueDate, isNull);
    expect(vm.dateChanged, isEmpty);
    vm.setDueDate(friday);
    expect(vm.differentDates, isFalse);
    expect(vm.dateChanged, {'b'}); // a has it already
    vm.setDueDate(null); // cleared
    expect(vm.dateChanged, {'a'});
    await vm.save();
    expect(src.saves.single.dueDate, isNull);
  });

  test('nothing changed writes nothing and says so', () async {
    final src = _Source([_as('a', due: friday)], students);
    final vm = await open(src);
    expect((await vm.save())!.nothingChanged, isTrue);
    expect(src.saves, isEmpty);
  });

  test('a student someone else adds meanwhile is not taken out', () async {
    final src = _Source([_as('a')], students);
    final vm = await open(src);
    vm.toggle('b', true);
    src.assignments.add([_as('a'), _as('c')]);
    await _settle();
    expect(vm.selected, {'a', 'b', 'c'});
    expect(vm.added, {'b'});
    expect(vm.removed, isEmpty);
  });

  test('missing answers: no new students, dates and removals still work',
      () async {
    final src = _Source([_as('a', due: friday), _as('b')], students)
      ..problems = _missing;
    final vm = await open(src);
    expect(vm.problems, hasLength(1)); // shown when the window opens
    vm.toggle('c', true);
    expect(await vm.save(), isNull);
    expect(src.saves, isEmpty);
    vm
      ..toggle('c', false)
      ..toggle('b', false);
    expect((await vm.save())!.removed, 1);
  });

  test('a draft: kept as a draft, or published after it is assigned', () async {
    final src = _Source(const [], students)..problems = _missing;
    final vm = await open(src, exercise: _ex(published: false));
    vm.toggle('a', true);
    expect(await vm.save(publish: true), isNull);
    expect(src.published, 0);
    final kept = (await vm.save())!; // nobody sees a draft
    expect(kept.stillDraft, isTrue);
    expect(src.published, 0);
    src.problems = const [];
    final o = (await vm.save(publish: true))!;
    expect(o.published, isTrue);
    expect(o.stillDraft, isFalse);
    expect(src.published, 1);
  });

  test('a failed save ends saving and keeps the ticks', () async {
    final src = _Source(const [], students)..failWith = StateError('offline');
    final vm = await open(src);
    vm.toggle('a', true);
    await expectLater(vm.save(), throwsStateError);
    expect(vm.saving, isFalse);
    expect(vm.selected, {'a'});
  });

  group('window', () {
    Future<void> pump(WidgetTester tester, _Source src,
        {bool published = true, Size size = const Size(900, 900)}) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => ExerciseAssignDialog(
                  exercise: _ex(published: published),
                  source: src,
                  ownerId: 't1',
                  canPublish: true,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows present dates and says what a save did', (tester) async {
      final src = _Source([_as('a', due: friday), _as('b')], students);
      await pump(tester, src);
      expect(find.text('Different dates'), findsOneWidget);
      expect(find.textContaining('due 1 Mar 2030'), findsOneWidget);
      expect(find.textContaining('no due date'), findsWidgets);
      await tester.tap(find.byTooltip('Clear the due date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name c'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Save ('));
      await tester.pumpAndSettle();
      expect(find.text('1 student added, 1 due date changed.'), findsOneWidget);
    });

    testWidgets('says so when the due date has passed', (tester) async {
      final src = _Source([_as('a', due: DateTime(2020, 3, 6))], students);
      await pump(tester, src);
      expect(find.textContaining('has passed'), findsNothing);
      await tester.tap(find.text('Name b'));
      await tester.pumpAndSettle();
      expect(find.textContaining('This due date has passed'), findsOneWidget);
    });

    testWidgets('names the worksheet and the questions on a phone',
        (tester) async {
      final src = _Source(const [], students)..problems = _missing;
      await pump(tester, src, size: const Size(360, 700));
      expect(tester.takeException(), isNull);
      expect(find.text('Not ready for students yet'), findsOneWidget);
      expect(find.text('SC1-04'), findsOneWidget);
      expect(find.text('No answers yet: questions 12, 15'), findsOneWidget);
      expect(find.text('Open worksheet'), findsOneWidget);
    });

    testWidgets('a draft offers Publish and assign', (tester) async {
      final src = _Source(const [], students);
      await pump(tester, src, published: false, size: const Size(360, 700));
      await tester.dragUntilVisible(find.text('Name a'),
          find.byType(CustomScrollView), const Offset(0, -100));
      await tester.tap(find.text('Name a'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish and assign'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(src.published, 1);
      expect(find.text('Published, 1 student added.'), findsOneWidget);
    });
  });
}
