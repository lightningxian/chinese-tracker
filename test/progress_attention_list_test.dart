// 2026-12-25: teachers see the students of their own classes first (no fixed
// teacher per student), and a used-up voucher reads well.
import 'package:chinese_tracker/features/progress/progress_attention_list.dart';
import 'package:chinese_tracker/features/progress/student_progress_report_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/models/app_user.dart';
import 'package:chinese_tracker/models/progress_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ProgressSummary _summary(String id, String name, List<String> teachers,
        {int left = 0, int? days}) =>
    ProgressSummary.fromMap(id, {
      'studentName': name,
      'level': 'HSK 2',
      'recentTeacherIds': teachers,
      'voucher': {'sessionsRemaining': left, 'daysLeft': days},
      'warnings': [
        {'id': 4, 'since': 1, 'detail': 'en', 'detailId': 'id'},
      ],
      'status': 'attention',
    });

void main() {
  final all = [
    _summary('u1', 'Budi', ['t1']),
    _summary('u2', 'Siti', ['t2'], left: 1),
  ];

  Future<List<String?>> pump(WidgetTester tester,
      {String? teacherId, List<AppUser> teachers = const []}) async {
    final asked = <String?>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProgressAttentionList(
            teacherId: teacherId,
            teachers: teachers,
            watch: ({teacherId}) {
              asked.add(teacherId);
              return Stream.value([
                for (final s in all)
                  if (teacherId == null || s.recentTeacherIds.contains(teacherId)) s,
              ]);
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return asked;
  }

  testWidgets('a teacher: my classes first, every student with the switch',
      (tester) async {
    final asked = await pump(tester, teacherId: 't1');
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Siti'), findsNothing);
    expect(find.text('No sessions left'), findsOneWidget);
    await tester.tap(find.text('All students'));
    await tester.pumpAndSettle();
    expect(find.text('Siti'), findsOneWidget);
    expect(find.text('1 session left'), findsOneWidget);
    expect(asked, ['t1', null]);
  });

  testWidgets('a teacher with no such student is told which list it is',
      (tester) async {
    await pump(tester, teacherId: 't9');
    expect(find.textContaining('your classes in the last 30 days'), findsOneWidget);
  });

  testWidgets('the admin filters by the teacher of the recent classes',
      (tester) async {
    await pump(tester, teachers: const [
      AppUser(uid: 't2', email: '', name: 'Pak Andi', role: 'teacher'),
    ]);
    expect(find.text('My classes'), findsNothing);
    expect(find.text('Budi'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String?>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pak Andi').last);
    await tester.pumpAndSettle();
    expect(find.text('Budi'), findsNothing);
    expect(find.text('Siti'), findsOneWidget);
  });

  test('the voucher warning says what is left', () {
    final l = AppLocalizationsEn();
    String title(int left, int? days) =>
        progressWarningTitle(l, 4, _summary('u', 'x', const [], left: left, days: days));
    expect(title(0, null), 'No sessions left');
    expect(title(2, 3), '2 sessions left');
    expect(title(6, 3), 'Voucher ends in 3 days');
    expect(title(6, 0), 'Voucher ends today');
    expect(all.first.warnings.single.words(indonesian: true), 'id');
    expect(const ProgressWarning(id: 1, since: null, detail: 'en').words(indonesian: true), 'en');
  });
}
