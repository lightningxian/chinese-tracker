import 'dart:convert';
import 'dart:io';

import 'package:chinese_tracker/features/landing/landing_texts_id.dart';
import 'package:chinese_tracker/models/landing_content.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 2026-12-14: the front page speaks Indonesian too.
void main() {
  test('the website and the app use the same Indonesian list', () {
    final js = File('web/landing_id.js').readAsStringSync();
    final body = js.substring(js.indexOf('window.ES_ID = ') + 15, js.lastIndexOf('};') + 1);
    expect((jsonDecode(body) as Map).cast<String, String>(), landingTextsId);
  });

  test('the questions are the same on the website and in the app', () {
    final html = File('web/index.html').readAsStringSync();
    final dart = File('lib/features/landing/landing_faq.dart').readAsStringSync();
    final rows = RegExp(r'<details class="card"><summary>([^<]+)<svg.*?</summary><p>([^<]+)</p>').allMatches(html);
    expect(rows.length, 9);
    for (final m in rows) {
      for (final text in [m[1]!, m[2]!]) {
        expect(dart, contains(text.replaceAll("'", r"\'")));
      }
    }
  });

  test('every text of the HTML front page has an Indonesian version', () {
    final html = File('web/index.html').readAsStringSync();
    var page = html.substring(html.indexOf('<div id="landing">'), html.indexOf('<script src="landing_id.js">'));
    // Filled in by the admin, prices, the language buttons.
    page = page
        .replaceAll(RegExp(r'<span[^>]*(data-es|data-price|id="year")[^>]*>[^<]*</span>'), '<x>')
        .replaceAll(RegExp(r'<p[^>]*data-(es|price)[^>]*>[^<]*</p>'), '<x>')
        .replaceAll(RegExp(r'<button type="button" data-lang[^>]*>[^<]*</button>'), '<x>');
    // The same in both languages.
    const same = {
      'HSK 1', 'HSK 2', 'HSK 3', 'HSK 4', 'HSK 5', 'HSK 6', 'HSK 1–6', //
      'Murid', 'Guru', 'Orang Tua', 'Admin', 'Easy Study', '.',
      '· Instagram', '@', '·', 'Privacy Policy · Kebijakan Privasi',
    };
    final missing = <String>[];
    for (final m in RegExp(r'>([^<>]+)<').allMatches(page)) {
      final t = m[1]!.replaceAll('&amp;', '&').trim().replaceAll(RegExp(r'\s+'), ' ');
      if (t.isEmpty || RegExp(r'[㐀-鿿]').hasMatch(t) || RegExp(r'^nǐ').hasMatch(t)) continue;
      if (!same.contains(t) && !landingTextsId.containsKey(t)) missing.add(t);
    }
    expect(missing, isEmpty);
    for (final d in [
      LandingContent.defaultHeroChip,
      LandingContent.defaultHeroText,
      LandingContent.defaultClassTimes,
    ]) {
      expect(landingTextsId.containsKey(d), isTrue, reason: d);
    }
  });

  test('spaces, prices and the admin\'s own words are kept', () {
    expect(landingInIndonesian('made '), 'jadi ');
    expect(landingInIndonesian('One-time registration: Rp 100.000'),
        'Pendaftaran (sekali saja): Rp 100.000');
    expect(landingInIndonesian('Libur 25 Desember'), 'Libur 25 Desember');
    expect(landingInIndonesian('From 1 Dec 2026'), 'Mulai 1 Dec 2026');
  });
}
