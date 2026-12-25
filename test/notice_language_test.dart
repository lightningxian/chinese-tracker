import 'package:chinese_tracker/features/announcements/announcements.dart';
import 'package:chinese_tracker/core/widgets/notification_sheet.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/two_language_delegates.dart';
import 'package:chinese_tracker/models/app_notification.dart';
import 'package:chinese_tracker/services/class_service.dart';
import 'package:chinese_tracker/services/firestore_service.dart';
import 'package:chinese_tracker/services/push_service.dart';
import 'package:chinese_tracker/services/timetable_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

// ignore: subtype_of_sealed_class
class _Doc extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Doc(this._data);
  final Map<String, dynamic> _data;
  @override
  String get id => 'x';
  @override
  Map<String, dynamic>? data() => _data;
}

class _Firestore extends Fake implements FirestoreService {}

// 2026-12-25: what the functions write is in English and in Indonesian; the
// app shows the one of its own language, and the English when there is no other.
void main() {
  const both = {
    'title': 'No longer your class',
    'body': 'HSK 2 on Mon 28 Dec 2026',
    'titleId': 'Bukan kelas Anda lagi',
    'bodyId': 'HSK 2 pada Senin 28 Des 2026',
  };
  const old = {'title': 'Old', 'body': 'Written before'};

  test('a notice shows in the language of the app', () {
    final n = AppNotification.fromFirestore(_Doc(both));
    expect((n.titleIn(indonesian: true), n.bodyIn(indonesian: true)),
        (both['titleId'], both['bodyId']));
    expect((n.titleIn(indonesian: false), n.bodyIn(indonesian: false)),
        (both['title'], both['body']));
  });

  test('a notice from before keeps its English text', () {
    final n = AppNotification.fromFirestore(_Doc(old));
    expect((n.titleIn(indonesian: true), n.bodyIn(indonesian: true)),
        ('Old', 'Written before'));
  });

  testWidgets('the bell shows the Indonesian text when the app is in Indonesian', (tester) async {
    await initializeDateFormatting('id');
    late BuildContext page;
    await tester.pumpWidget(Provider<FirestoreService>.value(
      value: _Firestore(),
      child: MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: (c) {
          page = c;
          return const SizedBox();
        })),
      ),
    ));
    showNotificationsSheet(context: page, role: 'teacher', notifications: [
      AppNotification.fromFirestore(_Doc(both)),
      AppNotification.fromFirestore(_Doc(old)),
    ]);
    await tester.pumpAndSettle();
    expect(find.text(both['titleId']!), findsOneWidget);
    expect(find.text(both['bodyId']!), findsOneWidget);
    expect(find.text(both['title']!), findsNothing);
    expect(find.text('Old'), findsOneWidget);
  });

  test('a closed day has both languages, News stays as typed', () {
    final a = Announcement.fromDoc(_Doc({...both, 'kind': 'closure'}));
    expect((a.titleIn(indonesian: true), a.bodyIn(indonesian: true)),
        (both['titleId'], both['bodyId']));
    expect(a.titleIn(indonesian: false), both['title']);
    final news = Announcement.fromDoc(_Doc({...old, 'kind': 'info'}));
    expect(news.titleIn(indonesian: true), 'Old');
  });

  test('a push in front of the open app: Indonesian from its data', () {
    const n = RemoteNotification(title: 'Your score', body: 'HSK 2: 80');
    const m = RemoteMessage(
        notification: n, data: {'titleId': 'Nilai Anda', 'bodyId': 'HSK 2: 80 poin'});
    expect(foregroundPushText(m, indonesian: true), 'Nilai Anda\nHSK 2: 80 poin');
    expect(foregroundPushText(m, indonesian: false), 'Your score\nHSK 2: 80');
    expect(
        foregroundPushText(
            const RemoteMessage(notification: n, data: {'titleId': '', 'bodyId': ''}),
            indonesian: true),
        'Your score\nHSK 2: 80');
    expect(foregroundPushText(const RemoteMessage(), indonesian: true), '');
  });

  test('a day closed without a reason has no name', () {
    expect(Holiday.fromMap('2026-12-28', const {'name': 'Centre closed'}).name, '');
    expect(Holiday.fromMap('2026-12-25', const {'name': 'Natal'}).name, 'Natal');
  });

  group('a refused save and the check of a schedule', () {
    tearDown(() => Intl.defaultLocale = null);

    final clash = {
      'reason': 'conflict',
      'reasons': [
        {'code': 'room', 'text': 'Main is taken.', 'textId': 'Main sudah dipakai.'},
        {'code': 'teacher', 'text': 'Only in English.'},
      ],
    };
    final refused = FirebaseFunctionsException(
        code: 'failed-precondition', message: 'Main is taken.', details: clash);

    test('say why in the language of the app', () {
      Intl.defaultLocale = 'id';
      expect(refusalText(refused), 'Main sudah dipakai. Only in English.');
      expect(
          ScheduleCheck.fromMap({
            'ok': false,
            'reasons': clash['reasons'],
            'warnings': [
              {'text': 'Few seats.', 'textId': 'Kursi sedikit.'}
            ],
          }),
          isA<ScheduleCheck>()
              .having((c) => c.reasons.first, 'reason', 'Main sudah dipakai.')
              .having((c) => c.warnings, 'warnings', ['Kursi sedikit.']));
      Intl.defaultLocale = 'en';
      expect(refusalText(refused), 'Main is taken. Only in English.');
    });

    test('without reasons the sentence of the server stays', () {
      Intl.defaultLocale = 'id';
      expect(
          refusalText(FirebaseFunctionsException(
              code: 'not-found', message: 'Schedule not found.')),
          'Schedule not found.');
    });
  });
}
