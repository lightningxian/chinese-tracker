import 'dart:typed_data';

import 'package:chinese_tracker/features/question_bank/hsk_paper_proofread_screen.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations.dart';
import 'package:chinese_tracker/models/hsk_paper_draft.dart';
import 'package:chinese_tracker/services/hsk_paper/hsk_paper_reader.dart';
import 'package:chinese_tracker/services/hsk_paper/paper_image_ops.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// Owner 2026-12-02: questions are added, removed and renumbered while
// proofreading; a question's own pictures change alone.
void main() {
  HskPaperProofreadViewModel vm() {
    final slots = [
      for (var n = 1; n <= 5; n++)
        HskSlot(number: n, skill: 'reading', section: 'S', page: 1, prompt: 'q$n'),
    ];
    return HskPaperProofreadViewModel(
      pages: [
        for (var p = 1; p <= 2; p++)
          PaperPage(
            number: p,
            width: 100,
            height: 100,
            text: '',
            png: _png,
            pictureBoxes: const [],
          ),
      ],
      draft: HskPaperDraft(slots: slots),
      pdfBytes: Uint8List(0),
      fileName: 'x.pdf',
    );
  }

  List<int> numbers(HskPaperProofreadViewModel m) => [for (final s in m.draft.slots) s.number];

  test('add after moves the taken numbers up and keeps edited marks', () {
    final m = vm();
    m.changed(m.draft.slots[3]); // question 4
    final added = m.addSlotAfter(m.draft.slots[1]); // after 2
    expect(added.number, 3);
    expect(numbers(m), [1, 2, 3, 4, 5, 6]);
    expect(m.draft.slots[2], same(added));
    expect(m.draft.slots[4].prompt, 'q4');
    expect(m.edited, {3, 5});
  });

  test('add after a gap takes the free number', () {
    final m = vm();
    m.removeSlot(m.draft.slots[2]); // 3 gone, no renumbering
    expect(numbers(m), [1, 2, 4, 5]);
    final added = m.addSlotAfter(m.draft.slots[1]);
    expect(added.number, 3);
    expect(numbers(m), [1, 2, 3, 4, 5]);
  });

  test('remove with renumbering', () {
    final m = vm();
    m.changed(m.draft.slots[4]); // 5
    m.removeSlot(m.draft.slots[1], renumber: true);
    expect(numbers(m), [1, 2, 3, 4]);
    expect([for (final s in m.draft.slots) s.prompt], ['q1', 'q3', 'q4', 'q5']);
    expect(m.edited, {4});
  });

  test('a number in use is refused; a free one sorts the list', () {
    final m = vm();
    final first = m.draft.slots.first;
    expect(m.setNumber(first, 3), isFalse);
    expect(m.setNumber(first, 9), isTrue);
    expect(numbers(m), [2, 3, 4, 5, 9]);
    expect(m.draft.slots.last, same(first));
  });

  test('own pictures change alone; a shared set changes together', () {
    final m = vm();
    const a = PixelBox(0, 0, 40, 40), b = PixelBox(50, 0, 90, 40);
    final s1 = m.draft.slots[0], s2 = m.draft.slots[1];
    m.setSlotPictures(s1, 2, const [a]);
    expect(s1.pictures, [a]);
    expect(s1.picturePage, 2);
    expect(s2.pictures, isEmpty);
    m.setSlotPictures(s1, 2, const []);
    expect(s1.pictures, isEmpty);

    for (final s in [s1, s2]) {
      s
        ..form = HskForm.picture
        ..picturePage = 1
        ..pictures = [a, b];
    }
    m.setSlotPictures(s1, 1, const [b]);
    expect(s2.pictures, [b]);
  });

  test('a question shows on the page of its pictures', () {
    final m = vm();
    final s = m.draft.slots[4];
    s.pictures = const [PixelBox(0, 0, 40, 40)];
    s.picturePage = 2;
    m.showPage(2);
    expect(m.visible, [same(s)]);
  });

  test('add on a page with no questions goes after the pages before', () {
    final m = vm();
    m.showPage(2);
    expect(m.visible, isEmpty);
    final added = m.addSlotOnPage(2);
    expect(added.number, 6);
    expect(added.page, 2);
    expect(m.visible, [same(added)]);
    final next = m.addSlotOnPage(2);
    expect(next.number, 7);
  });

  testWidgets('the question menu adds and deletes a question', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final m = vm();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: HskPaperProofreadScreen(
        viewModel: m,
        ownerId: 'admin',
        upload: (png, name) async => '',
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('No picture'), findsWidgets);

    await tester.tap(find.byTooltip('Question actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a question after this one'));
    await tester.pumpAndSettle();
    expect(numbers(m), [1, 2, 3, 4, 5, 6]);
    expect(m.draft.slots[1].prompt, '');

    await tester.tap(find.byTooltip('Question actions').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete this question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Number the questions after it one lower'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete this question'));
    await tester.pumpAndSettle();
    expect(numbers(m), [1, 2, 3, 4, 5]);
    expect(m.draft.slots[1].prompt, 'q2');

    expect(find.text('Add · delete'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Add a question on this page'), 300,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Add a question on this page'));
    await tester.pumpAndSettle();
    expect(numbers(m), [1, 2, 3, 4, 5, 6]);
  });
}

final _png = Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 100)));
