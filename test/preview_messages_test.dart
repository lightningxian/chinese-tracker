// Owner 2026-12-22: what the server refuses in a preview says so in the app's
// language, also where a service turns the error into its own.
import 'package:chinese_tracker/features/teaching/session_life.dart';
import 'package:chinese_tracker/features/tests/test_labels.dart';
import 'package:chinese_tracker/features/timetable/student_sessions_section.dart';
import 'package:chinese_tracker/features/timetable/teacher_availability_card.dart';
import 'package:chinese_tracker/core/utils/load_errors.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/services/teaching_day_service.dart';
import 'package:chinese_tracker/services/timetable_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

const _notAllowed =
    'Ini hanya pratinjau, jadi bagian ini tidak tersedia di sini.';

void main() {
  final l = lookupAppLocalizations(const Locale('id'));
  setUp(() => Intl.defaultLocale = 'id');
  tearDown(() => Intl.defaultLocale = null);

  Future<Object> errorOf(Future<void> Function() work) async {
    try {
      await work();
    } catch (e) {
      return e;
    }
    fail('was not refused');
  }

  test('booking and the waiting list', () async {
    final service = TimetableService(firestore: _Db(), functions: _Refuses());
    for (final work in [
      () => service.book('x'),
      () => service.cancel('x'),
      () => service.joinWaitlist('x'),
    ]) {
      final e = await errorOf(work) as BookingException;
      expect(bookingReasonText(l, e.reason), _notAllowed);
      expect(e.message, _notAllowed);
    }
    expect(bookingReasonText(l, 'full'), l.bookingFull);
    expect(bookingReasonText(l, ''), l.bookingFailed);
  });

  test('closing a class and asking for another time', () async {
    final service = TeachingDayService(firestore: _Db(), functions: _Refuses());
    for (final work in [
      () => service.close('x', const {}),
      () => service.requestChange('x', 'a', 'b'),
    ]) {
      final e = await errorOf(work) as TeachingDayException;
      expect(teachingDayReasonText(l, e), _notAllowed);
      // What the class pages show (ClassConcludeException, friendlyError).
      expect(e.message, _notAllowed);
      expect(friendlyError(e), _notAllowed);
    }
  });

  test('tests; other refusals keep the server\'s words', () {
    expect(testErrorMessage(l, _refused), _notAllowed);
    final other = FirebaseFunctionsException(
        code: 'permission-denied', message: 'Teachers only.');
    expect(testErrorMessage(l, other), 'Teachers only.');
    // What a purchase shows (PaymentException).
    expect(serverMessage(_refused, 'x'), _notAllowed);
    expect(serverMessage(other, 'x'), 'Teachers only.');
  });

  group('a day off', () {
    Future<_Timetable> open(WidgetTester tester, {Object? fail}) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = _Timetable(fail);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('id'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TeacherAvailabilityCard(
              teacher: const AppUser(
                  uid: 't1', email: '', name: 'T', role: 'teacher'),
              service: service,
            ),
          ),
        ),
      ));
      await tester.pump();
      return service;
    }

    Future<void> add(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).at(7), '2026-12-31');
      await tester.enterText(find.byType(TextField).at(8), 'Libur');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
    }

    testWidgets('that is refused says so and stays on the page',
        (tester) async {
      await open(tester, fail: _refused);
      await add(tester);
      expect(find.text(_notAllowed), findsOneWidget);
      expect(find.text('2026-12-31'), findsOneWidget);
      expect(find.text('Libur'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('that cannot be deleted says so', (tester) async {
      await open(tester, fail: _refused);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(find.text(_notAllowed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('that is added clears the boxes', (tester) async {
      final service = await open(tester);
      service.classes = 0;
      await add(tester);
      expect(service.added, ['t1 2026-12-31 Libur']);
      expect(find.text('Libur'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('says how many classes need another teacher', (tester) async {
      await open(tester);
      await add(tester);
      expect(find.text('2 kelas pada hari itu perlu guru pengganti.'),
          findsOneWidget);
    });
  });
}

final _refused = FirebaseFunctionsException(
    code: 'permission-denied',
    message: 'This is only a preview.',
    details: {'reason': 'preview'});

class _Db extends Fake implements FirebaseFirestore {}

class _Refuses extends Fake implements FirebaseFunctions {
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Call();
}

class _Call extends Fake implements HttpsCallable {
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      throw _refused;
}

class _Timetable extends Fake implements TimetableService {
  _Timetable(this.fail);
  final Object? fail;
  final added = <String>[];

  @override
  Stream<List<({String id, String teacherId, String date, String reason})>>
      watchDaysOff({String? teacherId}) => Stream.value(
          [(id: 'd1', teacherId: 't1', date: '2026-12-01', reason: '')]);

  @override
  Future<void> addDayOff(String teacherId, String date, String reason) async {
    if (fail case final e?) throw e;
    added.add('$teacherId $date $reason');
  }

  int classes = 2;

  @override
  Future<int> comingClassesOn(String teacherId, String date) async => classes;

  @override
  Future<void> deleteDayOff(String id) async {
    if (fail case final e?) throw e;
  }
}
