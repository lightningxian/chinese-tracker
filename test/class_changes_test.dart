// 2026-12-25: moving one class, one-off classes, the names of classmates.
// No Firebase: the callables are a fake.
import 'package:chinese_tracker/features/student/class_roster.dart';
import 'package:chinese_tracker/features/teacher/class_calendar_view_model.dart';
import 'package:chinese_tracker/features/teacher/class_form_view_model.dart';
import 'package:chinese_tracker/features/teaching/class_words.dart';
import 'package:chinese_tracker/features/teaching/move_class_dialog.dart';
import 'package:chinese_tracker/features/teaching/move_class_view_model.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/attendance_record.dart';
import 'package:chinese_tracker/models/class_session.dart';
import 'package:chinese_tracker/services/class_service.dart';
import 'package:chinese_tracker/services/timetable_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Intl;

const _busy = ConflictReason(
    code: 'teacher',
    text: 'Bu Sari already teaches Kelas B.',
    textId: 'Bu Sari sudah mengajar Kelas B.');

class _Data implements ClassEditData {
  final calls = <Map<String, dynamic>>[];
  final answers = <Object>[];

  Object _next(Map<String, dynamic> input) {
    calls.add(input);
    final a = answers.removeAt(0);
    if (a is Exception) throw a;
    return a;
  }

  @override
  Future<MoveResult> moveSession(Map<String, dynamic> input) async =>
      _next(input) as MoveResult;

  @override
  Future<List<ConflictReason>> saveClass(Map<String, dynamic> input) async =>
      _next(input) as List<ConflictReason>;
}

ClassSession _class({
  String scheduleId = 'k1',
  bool generated = true,
  String date = '2099-01-05',
  String status = 'scheduled',
  int booked = 0,
  bool isOpen = true,
  bool moved = false,
  MovedFrom? movedFrom,
  String room = 'Main',
}) =>
    ClassSession(
      id: 's1',
      teacherId: 't1',
      teacherName: 'Bu Sari',
      sessionDate: date,
      sessionTitle: 'Kelas A',
      startMinutes: 960,
      endMinutes: 1050,
      capacity: 8,
      isOpen: isOpen,
      room: room,
      status: status,
      generated: generated,
      scheduleId: scheduleId,
      bookedCount: booked,
      moved: moved,
      movedFrom: movedFrom,
    );

AttendanceRecord _record({bool booked = true, String status = ''}) =>
    AttendanceRecord(
      id: 's1_u1',
      sessionId: 's1',
      studentId: 'u1',
      teacherId: 't1',
      sessionDate: '2099-01-05',
      sessionTitle: 'Kelas A',
      startMinutes: 960,
      endMinutes: 1050,
      attended: false,
      joinedBy: 'student',
      booked: booked,
      status: status,
      studentName: 'Budi Santoso',
      studentNameChinese: '小明',
    );

AppUser _user(String uid, String role) =>
    AppUser(uid: uid, email: '', name: uid, role: role);

const _helper = HelperCannot(
  name: 'Bu Sari',
  why: ConflictReason(
      text: 'Bu Sari has a day off.', textId: 'Bu Sari libur pada hari itu.'),
);

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  group('move a class', () {
    test('a new start keeps the length; the old answer is forgotten', () async {
      final data = _Data()..answers.add(const ClassConflictException([_busy]));
      final vm = MoveClassViewModel(_class(), data: data);
      expect(vm.canSave, isFalse, reason: 'nothing changed yet');
      vm.setStart(600);
      expect(vm.end, 690);
      expect(await vm.move(), isNull);
      expect(vm.conflicts.single.words(indonesian: true), contains('sudah'));
      vm.setRoom('Sub Room');
      expect(vm.conflicts, isEmpty);
      vm.setEnd(600);
      expect(vm.canSave, isFalse);
    });

    test('a class without a room moves without one', () async {
      final data = _Data()..answers.add(const MoveResult(moved: 1));
      final vm = MoveClassViewModel(_class(room: ''), data: data);
      expect(vm.canSave, isFalse);
      vm.setStart(600);
      expect(vm.canSave, isTrue);
      await vm.move();
      expect(data.calls.single['room'], '');
    });

    test('students who cannot come are named first, then taken off', () async {
      final data = _Data()
        ..answers.addAll([
          const MoveResult(needsConfirm: true, students: [
            CannotMove(id: 'u1', name: 'Budi', reason: 'overlap'),
          ]),
          const MoveResult(moved: 3, removed: 1),
        ]);
      final vm = MoveClassViewModel(_class(), data: data)..setDate('2099-01-06');
      expect(await vm.move(), isNull);
      expect(vm.cannotCome.single.name, 'Budi');
      final done = await vm.move(anyway: true);
      expect((done!.moved, done.removed), (3, 1));
      expect(data.calls.first.containsKey('confirm'), isFalse);
      expect(data.calls.last, {
        'sessionId': 's1',
        'date': '2099-01-06',
        'startMinutes': 960,
        'endMinutes': 1050,
        'room': 'Main',
        'teacherId': 't1',
        'askHelpers': true,
        'confirm': true,
      });
    });

    test('a helper teacher who cannot come is named, then left off', () async {
      final data = _Data()
        ..answers.addAll([
          const MoveResult(needsConfirm: true, helpers: [_helper]),
          const MoveResult(moved: 2),
        ]);
      final vm = MoveClassViewModel(_class(), data: data)..setDate('2099-01-06');
      expect(await vm.move(), isNull);
      expect(vm.mustConfirm, isTrue);
      expect(vm.helpersCannot.single.name, 'Bu Sari');
      vm.setDate('2099-01-07');
      expect(vm.mustConfirm, isFalse, reason: 'the answer was about the old day');
      expect((await vm.move(anyway: true))!.moved, 2);
    });

    test('another failure is kept as the error', () async {
      final data = _Data()..answers.add(Exception('offline'));
      final vm = MoveClassViewModel(_class(), data: data)..setRoom('Sub Room');
      expect(await vm.move(), isNull);
      expect(vm.error, isA<Exception>());
      expect(vm.saving, isFalse);
    });

    test('only a class that has not started', () {
      expect(canMoveClass(_class()), isTrue);
      expect(canMoveClass(_class(scheduleId: '')), isTrue);
      expect(canMoveClass(_class(status: 'needs_teacher')), isTrue);
      expect(canMoveClass(_class(date: '2020-01-05')), isFalse);
      expect(canMoveClass(_class(status: 'cancelled')), isFalse);
    });

    testWidgets('the dialog, in Indonesian', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = _Data()
        ..answers.addAll([
          const ClassConflictException([_busy]),
          const MoveResult(needsConfirm: true, helpers: [_helper], students: [
            CannotMove(id: 'u1', name: 'Budi', reason: 'expired'),
          ]),
          const MoveResult(moved: 2, removed: 1),
        ]);
      MoveResult? done;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('id'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => done = await showDialog<MoveResult>(
              context: context,
              builder: (_) => MoveClassDialog(
                session: _class(),
                data: data,
                teachers: Stream.value([_user('t1', 'teacher')]),
                rooms: Stream.value(const ['Main', 'Sub Room']),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Pindahkan');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(find.text('Main'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sub Room').last);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bu Sari sudah mengajar Kelas B.'), findsOneWidget);

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.textContaining('Bu Sari sudah'), findsNothing);
      expect(find.textContaining('Budi: vouchernya berakhir'), findsOneWidget);
      expect(find.text('Guru pendamping tidak bisa ikut:'), findsOneWidget);
      expect(find.textContaining('Bu Sari libur'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Tetap pindahkan'));
      await tester.pumpAndSettle();
      expect(done?.removed, 1);
      expect(data.calls.last['confirm'], isTrue);
      expect(find.byType(MoveClassDialog), findsNothing);
    });

    test('where it came from; the room only when that changed', () {
      final l = AppLocalizationsEn();
      MovedFrom from(String room) => MovedFrom(
          date: '2099-01-05', startMinutes: 960, endMinutes: 1050, room: room);
      expect(movedFromText(l, _class()), isNull);
      expect(movedFromText(l, _class(moved: true, movedFrom: from('Main'))), isNull,
          reason: 'back at its old place');
      final same = movedFromText(
          l, _class(date: '2099-01-07', moved: true, movedFrom: from('Main')))!;
      expect(same, contains('16:00'));
      expect(same, isNot(contains('Main')));
      expect(movedFromText(l, _class(moved: true, movedFrom: from('Sub Room'))),
          contains('Sub Room'));
      expect(MovedFrom.fromMap('x'), isNull);
    });
  });

  group('a one-off class', () {
    Future<List<ConflictReason>?> save(ClassFormViewModel vm,
            {bool anyway = false}) =>
        vm.save(
            title: ' Kelas pengganti ',
            date: '2099-01-05',
            startMinutes: 960,
            endMinutes: 1050,
            capacity: 8,
            room: 'Main',
            anyway: anyway);

    test('an admin picks the teacher; students can book it', () async {
      final data = _Data()..answers.add(const <ConflictReason>[]);
      final vm = ClassFormViewModel(data: data, isAdmin: true, ownUid: 'admin')
        ..setTeacher('t2')
        ..setLevel('HSK 3');
      expect(await save(vm), isEmpty);
      expect(data.calls.single, {
        'title': 'Kelas pengganti',
        'date': '2099-01-05',
        'startMinutes': 960,
        'endMinutes': 1050,
        'room': 'Main',
        'capacity': 8,
        'level': 'HSK 3',
        'teacherId': 't2',
        'bookable': true,
        'isOpen': true,
      });
    });

    test('a teacher\'s class is always their own; an edit names the class',
        () async {
      final data = _Data()..answers.add(const <ConflictReason>[]);
      final vm = ClassFormViewModel(
        data: data,
        isAdmin: false,
        ownUid: 't1',
        existing: _class(scheduleId: '', generated: false),
      );
      expect(vm.bookable, isFalse, reason: 'an old class stays as it was');
      await save(vm);
      expect(data.calls.single['teacherId'], 't1');
      expect(data.calls.single['sessionId'], 's1');
      expect(data.calls.single.containsKey('isOpen'), isFalse);
    });

    test('a clash is not "save anyway"; students in the way are', () async {
      final data = _Data()
        ..answers.addAll([
          const ClassConflictException([_busy]),
          const ClassConflictException([
            ConflictReason(code: 'students', text: 'Budi has another class.'),
          ]),
          const <ConflictReason>[],
        ]);
      final vm = ClassFormViewModel(data: data, isAdmin: true, ownUid: 'admin');
      expect(await save(vm), isNull);
      expect(vm.canSaveAnyway, isFalse);
      expect(await save(vm), isNull);
      expect(vm.canSaveAnyway, isTrue);
      expect(await save(vm, anyway: true), isEmpty);
      expect(data.calls.last['confirm'], isTrue);
    });

    test('who edits and who deletes', () {
      final admin = _user('a', 'admin');
      final own = _user('t1', 'teacher');
      final other = _user('t2', 'teacher');
      final oneOff = _class(scheduleId: '');
      expect(canEditClass(oneOff, admin), isTrue);
      expect(canEditClass(oneOff, own), isTrue);
      expect(canEditClass(oneOff, other), isFalse);
      expect(canEditClass(oneOff, null), isFalse);
      // Bookable does not mean "from the timetable"; a schedule does.
      expect(canEditClass(_class(), admin), isFalse);
      expect(canDeleteClass(oneOff, const []), isTrue);
      expect(canDeleteClass(oneOff, [_record()]), isFalse);
      expect(canDeleteClass(_class(scheduleId: '', booked: 1), const []), isFalse);
      expect(canDeleteClass(_class(), const []), isFalse);
    });
  });

  group('the server\'s answers', () {
    test('counts or lists', () {
      final r = MoveResult.fromMap({
        'ok': true,
        'moved': 4,
        'removed': [1, 2],
      });
      expect((r.moved, r.removed, r.needsConfirm), (4, 2, false));
      final ask = MoveResult.fromMap({
        'needsConfirm': true,
        'students': [
          {'id': 'u1', 'name': 'Budi', 'reason': 'expired'},
        ],
      });
      expect(ask.students.single.reason, 'expired');
    });

    test('reasons without Indonesian fall back to the English words', () {
      final list = ConflictReason.listOf([
        {'code': 'room', 'text': 'Main is taken.'},
        'plain',
        3,
      ]);
      expect(list.map((r) => r.words(indonesian: true)),
          ['Main is taken.', 'plain']);
      expect(ConflictReason.listOf(null), isEmpty);
    });

    test('the timetable\'s own check follows the app language', () {
      addTearDown(() => Intl.defaultLocale = null);
      ScheduleCheck check() => ScheduleCheck.fromMap({
            'ok': false,
            'reasons': [
              {'code': 'room', 'text': 'Pick a room.', 'textId': 'Pilih ruangan.'},
            ],
          });
      expect(check().reasons, ['Pick a room.']);
      Intl.defaultLocale = 'id';
      expect(check().reasons, ['Pilih ruangan.']);
    });
  });

  group('classmates', () {
    test('the own row has the full label, once', () {
      final r = ClassRoster.of(
          names: const ['小明', '小明', 'Siti'], own: _record(), bookedCount: 3);
      expect(r.mine, '小明 (Budi Santoso)');
      expect(r.classmates, ['小明', 'Siti']);
      expect(r.count, 3);
    });

    test('not in the class, or taken off it', () {
      for (final own in [null, _record(booked: false, status: 'cancelled')]) {
        final r = ClassRoster.of(names: const ['Siti'], own: own, bookedCount: 1);
        expect(r.mine, isNull);
        expect(r.classmates, ['Siti']);
      }
    });

    test('no list yet: the counts still make sense', () {
      expect(ClassRoster.of(names: null, own: null, bookedCount: 5).count, 5);
      final me = ClassRoster.of(names: null, own: _record(), bookedCount: 0);
      expect(me.count, 1);
      expect(me.mine, isNotNull);
    });
  });
}
