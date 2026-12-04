import 'package:chinese_tracker/models/landing_content.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-04: the admin's Landing page (notices and texts).
void main() {
  const holiday = LandingNotice(
    id: 'a',
    title: 'Libur akhir tahun',
    tone: LandingNotice.toneHoliday,
    fromDate: '2026-12-20',
    toDate: '2027-01-04',
  );

  test('a notice shows only between its dates, both days included', () {
    expect(holiday.showsOn('2026-12-19'), isFalse);
    expect(holiday.showsOn('2026-12-20'), isTrue);
    expect(holiday.showsOn('2027-01-04'), isTrue);
    expect(holiday.showsOn('2027-01-05'), isFalse);
    expect(holiday.endedBefore('2027-01-05'), isTrue);
    const open = LandingNotice(id: 'b', title: 'Open', fromDate: '2026-12-01');
    expect(open.showsOn('2030-01-01'), isTrue);
  });

  test('active notices: today only, newest start first, no blank titles', () {
    const later = LandingNotice(id: 'c', title: 'New class', fromDate: '2026-12-22');
    const blank = LandingNotice(id: 'd', title: '', fromDate: '2026-12-01');
    const c = LandingContent(notices: [holiday, later, blank]);
    expect(c.activeNotices('2026-12-23').map((n) => n.id), ['c', 'a']);
    expect(c.activeNotices('2026-12-21').map((n) => n.id), ['a']);
  });

  test('empty texts keep the built-in wording', () {
    const c = LandingContent(phone: '  ', instagram: '@@new.ig');
    expect(c.phoneText, LandingContent.defaultPhone);
    expect(c.heroChipText, LandingContent.defaultHeroChip);
    expect(c.instagramText, 'new.ig');
    expect(c.whatsAppNumber, '6282333836362');
  });

  test('WhatsApp number from a local phone', () {
    expect(LandingContent.toWhatsAppNumber('0812-3456-7890'), '6281234567890');
    expect(LandingContent.toWhatsAppNumber('+62 812 3456 7890'), '6281234567890');
  });

  test('round trip through the stored map', () {
    const c = LandingContent(
      notices: [holiday],
      heroText: 'Hello',
      address: 'Jl. Baru 1',
      instagram: '@x',
    );
    final back = LandingContent.fromMap(c.toMap());
    expect(back.notices.single.title, holiday.title);
    expect(back.notices.single.tone, LandingNotice.toneHoliday);
    expect(back.heroText, 'Hello');
    expect(back.instagram, 'x');
    expect(LandingContent.fromMap(null).notices, isEmpty);
  });
}
