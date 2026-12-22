// Owner 2026-12-22: the Today card on the student home, true texts for a
// student without homework or level, and the contact button with a message.
import 'dart:async';
import 'dart:io';

import 'package:chinese_tracker/core/utils/next_class.dart';
import 'package:chinese_tracker/core/widgets/contact_centre_button.dart';
import 'package:chinese_tracker/core/widgets/exercise_widgets.dart';
import 'package:chinese_tracker/core/widgets/first_load.dart';
import 'package:chinese_tracker/core/widgets/live_values.dart';
import 'package:chinese_tracker/features/student/student_class_detail_screen.dart';
import 'package:chinese_tracker/features/student/student_home_tab.dart';
import 'package:chinese_tracker/features/student/widgets/today_card.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/class_session.dart';
import 'package:chinese_tracker/models/exercise.dart';
import 'package:chinese_tracker/models/exercise_assignment.dart';
import 'package:chinese_tracker/models/exercise_mistakes.dart';
import 'package:chinese_tracker/models/exercise_result.dart';
import 'package:chinese_tracker/models/landing_content.dart';
import 'package:chinese_tracker/models/lesson.dart';
import 'package:chinese_tracker/models/student_assigned_exercise.dart';
import 'package:chinese_tracker/models/student_class_term.dart';
import 'package:chinese_tracker/models/student_progress.dart';
import 'package:chinese_tracker/services/timetable_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

StudentAssignedExercise _homework(String id, {DateTime? due}) =>
    StudentAssignedExercise(
      exercise: Exercise(
        id: id,
        title: id,
        instructions: '',
        order: 0,
        teacherId: 't1',
        questions: const [],
        isPublished: true,
        bankSheets: const ['H1'],
      ),
      assignment: ExerciseAssignment(
        id: '${id}_s1',
        exerciseId: id,
        studentId: 's1',
        teacherId: 't1',
        dueDate: due,
      ),
    );

BookableSession _session(
  String id,
  String date, {
  int start = 960,
  int end = 1050,
  String status = 'scheduled',
}) =>
    BookableSession(
      id: id,
      title: 'Class $id',
      date: date,
      startMinutes: start,
      endMinutes: end,
      room: 'Main',
      teacherName: '',
      level: '',
      capacity: 8,
      bookedCount: 1,
      status: status,
    );

/// The student's record on a class. [added] = put on it by staff, which
/// writes `attended` and no `booked`.
AttendanceRecord _visit(
  String id,
  String date, {
  int start = 960,
  int end = 1050,
  bool added = false,
  String status = '',
  bool closed = false,
}) =>
    AttendanceRecord(
      id: '${id}_s1',
      sessionId: id,
      studentId: 's1',
      teacherId: 't1',
      sessionDate: date,
      sessionTitle: 'Class $id',
      startMinutes: start,
      endMinutes: end,
      attended: added,
      booked: !added,
      joinedBy: added ? 'teacher' : 'student',
      status: status,
      closed: closed,
    );

ExerciseResult _result(String exerciseId, {DateTime? at}) => ExerciseResult(
      id: 'r_$exerciseId',
      studentId: 's1',
      exerciseId: exerciseId,
      score: 80,
      exerciseTitle: exerciseId,
      correct: 8,
      total: 10,
      submittedAt: at ?? DateTime.now(),
    );

ClassSession _class({String level = '', String title = 'Private Budi'}) =>
    ClassSession(
      id: 'c1',
      teacherId: 't1',
      sessionDate: '2025-12-23',
      sessionTitle: title,
      startMinutes: 960,
      endMinutes: 1050,
      capacity: 8,
      isOpen: true,
      level: level,
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id');
    // Real letter widths: the page length on a phone is checked below.
    final font = File('assets/fonts/NotoSansSC-Reading.ttf').readAsBytesSync();
    await (FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(font))))
        .load();
  });

  // 23 Dec 2026, 10:00 on the device (and in Jakarta for the class tests).
  final now = DateTime(2026, 12, 23, 10);

  group('what to do today', () {
    TodayPlan plan(List<StudentAssignedExercise> items,
            {Set<String> done = const {}, int mistakes = 0}) =>
        todayPlan(assigned: items, done: done, mistakesDue: mistakes, now: now);
    DateTime due(int days) => DateTime(2026, 12, 23 + days, 23, 59, 59);

    test('the order: overdue, due in 3 days, mistakes, other, Quiz', () {
      final late = _homework('late', due: due(-1));
      final soon = _homework('soon', due: due(3));
      final later = _homework('later', due: due(4));
      final open = _homework('open');

      var p = plan([open, later, soon, late], mistakes: 5);
      expect((p.task, p.homework?.exercise.id), (TodayTask.overdue, 'late'));

      p = plan([open, later, soon], mistakes: 5);
      expect((p.task, p.homework?.exercise.id), (TodayTask.dueSoon, 'soon'));

      p = plan([open, later], mistakes: 5);
      expect((p.task, p.homework, p.mistakesDue), (TodayTask.mistakes, null, 5));

      p = plan([open, later]);
      expect((p.task, p.homework?.exercise.id), (TodayTask.homework, 'later'));

      expect(plan([open]).task, TodayTask.homework);
      expect(plan(const []).task, TodayTask.quiz);
    });

    test('due today is not overdue; the oldest overdue one goes first', () {
      expect(plan([_homework('a', due: due(0))]).task, TodayTask.dueSoon);
      final p = plan([
        _homework('yesterday', due: due(-1)),
        _homework('last week', due: due(-7)),
      ]);
      expect(p.homework?.exercise.id, 'last week');
    });

    test('homework handed in is never offered', () {
      final p = plan([_homework('late', due: due(-1))], done: {'late'});
      expect(p.task, TodayTask.quiz);
    });
  });

  group('next class', () {
    // 11:00 in Jakarta, given as an instant: the device zone is no matter.
    final at11 = DateTime.utc(2026, 12, 23, 4);

    test('the first booked one that has not ended, any day ahead', () {
      final far = _visit('far', '2027-01-04');
      final ended = _visit('ended', '2026-12-23', start: 540, end: 660);
      final visits = [
        far,
        _visit('evening', '2026-12-28', start: 1080, end: 1170),
        _visit('noon', '2026-12-28', start: 720, end: 810),
        ended,
        _visit('given back', '2026-12-24', status: 'cancelled'),
        _visit('closed early', '2026-12-23', added: true, closed: true),
        _visit('past', '2026-12-22'),
      ];
      expect(nextBookedClass(visits, now: at11)?.sessionId, 'noon');
      expect(nextBookedClass([far], now: at11)?.sessionId, 'far');
      expect(nextBookedClass([ended], now: at11), isNull);
      expect(nextBookedClass(const [], now: at11), isNull);
    });

    test('a class going on still counts', () {
      final v = _visit('on', '2026-12-23', start: 600, end: 661);
      expect(nextBookedClass([v], now: at11)?.sessionId, 'on');
    });

    test('added by staff counts, not on a class that was cancelled', () {
      final v = _visit('w', '2026-12-24', added: true);
      expect(nextBookedClass([v], now: at11)?.sessionId, 'w');
      expect(nextBookedClass([v], over: {'w'}, now: at11), isNull);
    });

    test('today and tomorrow in words, in Jakarta', () {
      final l = lookupAppLocalizations(const Locale('en'));
      // 18:00 UTC on the 22nd is already the 23rd in Jakarta.
      final late = DateTime.utc(2026, 12, 22, 18);
      expect(classDayLabel(l, '2026-12-23', now: late), 'Today');
      expect(classDayLabel(l, '2026-12-24', now: late), 'Tomorrow');
      expect(classDayLabel(l, '2026-12-29', now: late), 'Tue, 29 Dec 2026');
    });
  });

  group('the page', () {
    late List<String> opened;
    late List<int> tabs;

    setUp(() {
      opened = [];
      tabs = [];
      ContactCentreButton.readContent =
          () async => const LandingContent(phone: '0812-0000-1111');
    });

    Map<String, Stream<Object?>> lists({
      List<StudentAssignedExercise> assigned = const [],
      List<ExerciseResult> results = const [],
      int mistakes = 0,
      List<BookableSession> sessions = const [],
      List<AttendanceRecord> visits = const [],
      List<Lesson> lessons = const [],
    }) =>
        {
          'results': Stream.value(results),
          'assigned': Stream.value(assigned),
          'mistakes': Stream.value(ExerciseMistakes([
            for (var i = 0; i < mistakes; i++)
              MistakeItem(
                  questionId: 'q$i', exerciseId: 'e', dueDay: '20200101'),
          ])),
          'terms': Stream.value(const <StudentClassTerm>[]),
          'lessons': Stream.value(lessons),
          'progress': Stream.value(const <StudentProgress>[]),
          'visits': Stream.value(visits),
          'sessions': Stream.value(sessions),
        };

    Future<void> pump(
      WidgetTester tester,
      Map<String, Stream<Object?>> streams, {
      String? level = 'HSK 1',
      double width = 375,
      String locale = 'en',
      bool settle = true,
    }) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget page(BuildContext _, GoRouterState state) {
        opened.add('${state.uri}');
        return const Scaffold();
      }

      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => Scaffold(
            body: LiveValues(
              streams: {
                for (final e in streams.entries) e.key: () => e.value,
              },
              builder: (_, live) => StudentHomeView(
                student: AppUser(
                  uid: 's1',
                  email: 's@x.id',
                  name: 'Budi',
                  role: 'student',
                  level: level,
                ),
                live: live,
                remainingSessions: (_) => 5,
                onOpenTab: tabs.add,
                announcements: const Text('NEWS'),
                sessions: const Text('SESSIONS'),
              ),
            ),
          ),
        ),
        GoRoute(path: '/student/:a', builder: page),
        GoRoute(path: '/student/:a/:b', builder: page),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        key: UniqueKey(),
        routerConfig: router,
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ));
      settle ? await tester.pumpAndSettle() : await tester.pump();
      expect(tester.takeException(), isNull);
    }

    Finder inToday(Finder f) =>
        find.descendant(of: find.byType(TodayCard), matching: f);
    DateTime day(int plus) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day + plus);
    }

    testWidgets('next class with day, time and room opens the class',
        (tester) async {
      await pump(
        tester,
        lists(
          sessions: [_session('c9', '2099-01-05')],
          visits: [_visit('c9', '2099-01-05')],
        ),
      );
      expect(find.text('Next class: Mon, 5 Jan 2099, 16:00–17:30'),
          findsOneWidget);
      expect(find.text('Main · Class c9'), findsOneWidget);
      expect(find.text('Book a class'), findsNothing);
      await tester.tap(find.textContaining('Next class'));
      await tester.pumpAndSettle();
      expect(opened, ['/student/class/c9']);
    });

    testWidgets('put on a class by staff: a timetable class, or one by hand',
        (tester) async {
      await pump(
        tester,
        lists(
          sessions: [_session('c9', '2099-01-05')],
          visits: [_visit('c9', '2099-01-05', added: true)],
        ),
      );
      expect(find.text('Main · Class c9'), findsOneWidget);

      // Made by hand: not in the timetable list; and that list may fail.
      final byHand = [_visit('h1', '2099-01-05', added: true)];
      for (final streams in [
        lists(visits: byHand),
        lists(visits: byHand)..['sessions'] = Stream.error(StateError('x')),
      ]) {
        await pump(tester, streams);
        expect(find.text('Next class: Mon, 5 Jan 2099, 16:00–17:30'),
            findsOneWidget);
        expect(find.text('Class h1'), findsOneWidget, reason: 'no room');
        expect(find.text('No class booked yet'), findsNothing);
        await tester.tap(find.textContaining('Next class'));
        await tester.pumpAndSettle();
      }
      expect(opened, ['/student/class/h1', '/student/class/h1']);
    });

    testWidgets('a cancelled timetable class is not the next class',
        (tester) async {
      await pump(
        tester,
        lists(
          sessions: [_session('c9', '2099-01-05', status: 'cancelled')],
          visits: [_visit('c9', '2099-01-05', added: true)],
        ),
      );
      expect(find.text('No class booked yet'), findsOneWidget);
    });

    testWidgets('no class: Book a class opens the Classes tab',
        (tester) async {
      await pump(tester, lists());
      expect(find.text('No class booked yet'), findsOneWidget);
      await tester.tap(find.text('Book a class'));
      expect(tabs, [1]);
    });

    testWidgets('each task opens its own page', (tester) async {
      Future<void> tap(String label) async {
        await tester.tap(inToday(find.text(label)));
        await tester.pumpAndSettle();
      }

      await pump(tester,
          lists(assigned: [_homework('hw', due: day(-1))], mistakes: 2));
      expect(inToday(find.text('Homework is overdue')), findsOneWidget);
      expect(inToday(find.byType(FilledButton)), findsOneWidget);
      await tap('Start');

      await pump(tester, lists(assigned: [_homework('hw2', due: day(1))]));
      expect(inToday(find.text('Homework due: Tomorrow')), findsOneWidget);
      await tap('Start');

      await pump(tester, lists(assigned: [_homework('hw3')], mistakes: 2));
      expect(inToday(find.text('2 to practise today')), findsOneWidget);
      await tap('Practise');

      await pump(tester, lists());
      await tap('Play the Quiz');

      expect(opened, [
        '/student/exercise/hw',
        '/student/exercise/hw2',
        '/student/mistakes',
        '/student/quiz',
      ]);
    });

    testWidgets('a My mistakes round counts for the streak', (tester) async {
      final results = [_result('old', at: day(-2))];
      await pump(tester, lists(results: results));
      expect(find.textContaining('streak'), findsNothing);

      await pump(
        tester,
        lists(results: results)
          ..['mistakes'] = Stream.value(ExerciseMistakes(const [], day(-1))),
      );
      expect(find.text('2-day streak'), findsOneWidget);
    });

    testWidgets('nothing is claimed while the lists are on their way',
        (tester) async {
      await pump(
        tester,
        {
          for (final k in lists().keys)
            k: Stream.fromFuture(Completer<Object?>().future),
        },
        settle: false,
      );
      expect(inToday(find.byType(LoadingBlock)), findsNWidgets(2));
      expect(inToday(find.byType(Text)), findsNothing);
      expect(find.text('0'), findsNothing);
      expect(find.text('no voucher yet'), findsNothing);
      expect(find.text('Play the Quiz'), findsNothing);
    });

    testWidgets('a list that failed is not "no class" or homework',
        (tester) async {
      await pump(
        tester,
        lists(assigned: [_homework('hw', due: day(-1))])
          ..['visits'] = Stream.error(StateError('x'))
          ..['results'] = Stream.error(StateError('x'))
          ..['terms'] = Stream.error(StateError('x')),
      );
      expect(find.text('No class booked yet'), findsNothing);
      expect(find.text('Homework is overdue'), findsNothing);
      expect(inToday(find.text('Book a class')), findsOneWidget);
      expect(find.text('no voucher yet'), findsNothing);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('order on a phone, and one homework card less than before',
        (tester) async {
      await pump(
        tester,
        lists(
          assigned: [
            _homework('first', due: day(-1)),
            _homework('second', due: day(5)),
            _homework('third', due: day(6)),
            _homework('old'),
          ],
          results: [_result('old')],
        ),
      );
      double y(Finder f) => tester.getTopLeft(f).dy;
      final order = [
        y(find.text('NEWS')),
        y(find.text('Hello, Budi')),
        y(find.byType(TodayCard)),
        y(find.text('Sessions left')),
        y(find.text('Continue learning')),
        y(find.text('SESSIONS')),
        y(find.text('Grades')),
      ];
      expect(order, [...order]..sort());
      expect(y(find.text('Materials')), closeTo(order.last, 2));

      // The one on the Today card is not listed again; one more is shown.
      expect(find.byType(AssignedExerciseCard), findsOneWidget);
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsOneWidget);
      expect(find.text('third'), findsNothing);
      await tester.tap(find.text('See all (3)'));
      expect(tabs, [2]);

      // The scores open from the tile.
      await tester.tap(find.text('Exercises done'));
      expect(tabs, [2, 3]);

      // It takes the place of the second homework card.
      expect(tester.getSize(find.byType(TodayCard)).height, lessThan(140));
    });

    testWidgets('all lessons done, nothing open', (tester) async {
      await pump(
        tester,
        lists(assigned: [_homework('old')], results: [_result('old')], lessons: const [
          Lesson(
            id: 'l1',
            title: 'Lesson one',
            unit: '1',
            content: '',
            order: 1,
            teacherId: 't1',
            level: 'HSK 1',
          ),
        ])
          ..['progress'] = Stream.value(const [
            StudentProgress(
                id: 'p', studentId: 's1', lessonId: 'l1', completed: true),
          ]),
      );
      expect(find.textContaining('you completed every available lesson'),
          findsOneWidget);
      expect(find.text('1 done'), findsNothing, reason: 'it is on the tile');
      expect(find.text('Next lesson'), findsNothing);
    });

    testWidgets('no homework: the Quiz, not "set your level in Profile"',
        (tester) async {
      await pump(tester, lists());
      expect(
        find.text('Your teacher will give you homework here. '
            'Start with the Quiz.'),
        findsOneWidget,
      );
      expect(find.byType(ContactCentreButton), findsNothing);
      // Once: the Today card has it.
      expect(find.text('Play the Quiz'), findsOneWidget);
      await tester.tap(find.text('Play the Quiz'));
      await tester.pumpAndSettle();
      expect(opened, ['/student/quiz']);
    });

    testWidgets('no level: the centre sets it, with the contact button',
        (tester) async {
      await pump(tester, lists(), level: null);
      expect(find.textContaining('The centre sets your HSK level'),
          findsOneWidget);
      expect(
          find.widgetWithText(ContactCentreButton, 'Chat with us'),
          findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Play the Quiz'), findsNothing);
    });

    testWidgets('fits a small phone in Indonesian and a wide screen',
        (tester) async {
      final data = [
        _homework('Latihan membaca yang judulnya panjang sekali', due: day(2)),
        _homework('b'),
        _homework('c'),
      ];
      await pump(tester, lists(assigned: data), width: 320, locale: 'id');
      expect(find.byType(AssignedExerciseCard), findsOneWidget);
      await pump(tester, lists(assigned: data), width: 1200);
      expect(find.byType(AssignedExerciseCard), findsNWidgets(2));
    });
  });

  test('no text tells a student to set the level in Profile', () {
    for (final code in ['en', 'id']) {
      final l = lookupAppLocalizations(Locale(code));
      for (final text in [
        l.studentHomeNoPracticeSubtitle,
        l.studentHomeNoLevel,
        l.studentLessonsSetLevel,
        l.studentLessonsNoExercisesSetLevel,
        l.studentLessonsWillAppear('HSK 1'),
        l.studentLessonsNoPublishedExercises('HSK 1'),
      ]) {
        expect(text, isNot(matches(RegExp('in Profile|di Profil'))));
      }
    }
  });

  group('contact button', () {
    final uris = <Uri>[];
    setUp(() {
      uris.clear();
      ContactCentreButton.openUri = (uri) async => uris.add(uri);
      ContactCentreButton.readContent =
          () async => const LandingContent(phone: '0812-0000-1111');
    });

    Future<void> pump(WidgetTester tester, Widget button) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: button),
      ));
      await tester.pump();
    }

    testWidgets('as before without a message or label', (tester) async {
      await pump(tester, const ContactCentreButton());
      await tester.tap(find.text('Need help? WhatsApp us'));
      expect('${uris.single}', 'https://wa.me/6281200001111');
    });

    testWidgets('the message is encoded; it opens in the tap itself',
        (tester) async {
      await pump(
        tester,
        const ContactCentreButton(
            label: 'Ask', message: 'Class on Tue, 16:00 (HSK 1) & more?'),
      );
      await tester.tap(find.text('Ask'));
      // No pump in between: nothing was awaited before opening.
      expect('${uris.single}',
          'https://wa.me/6281200001111?text=Class%20on%20Tue%2C%2016%3A00%20(HSK%201)%20%26%20more%3F');
      expect(uris.single.queryParameters['text'],
          'Class on Tue, 16:00 (HSK 1) & more?');
    });

    test('the class question: day, time, level, never the class title', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final id = lookupAppLocalizations(const Locale('id'));
      expect(
        StudentClassDetailScreen.contactMessage(en, _class(level: 'HSK 1')),
        'Question about my class on Tue 23 Dec, 16:00 (HSK 1)',
      );
      expect(
        StudentClassDetailScreen.contactMessage(id, _class()),
        'Pertanyaan tentang kelas saya pada Sel 23 Des, 16:00',
      );
    });
  });
}
