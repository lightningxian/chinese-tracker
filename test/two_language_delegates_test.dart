// Build 10: the two-language delegates must give the same texts and date
// formats as Flutter's own (all-language) delegates.
import 'package:chinese_tracker/l10n/two_language_delegates.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  LocalizationsDelegate<T> ours<T>() => appLocalizationsDelegates
      .whereType<LocalizationsDelegate<T>>()
      .single;

  for (final locale in const [Locale('en'), Locale('id')]) {
    test('Material texts and dates match Flutter for $locale', () async {
      final a = await ours<MaterialLocalizations>().load(locale);
      final b = await GlobalMaterialLocalizations.delegate.load(locale);
      final day = DateTime(2026, 12, 9);
      expect(a.runtimeType, b.runtimeType);
      expect(a.okButtonLabel, b.okButtonLabel);
      expect(a.cancelButtonLabel, b.cancelButtonLabel);
      expect(a.formatMediumDate(day), b.formatMediumDate(day));
      expect(a.formatFullDate(day), b.formatFullDate(day));
      expect(a.formatCompactDate(day), b.formatCompactDate(day));
      expect(a.formatMonthYear(day), b.formatMonthYear(day));
      expect(a.formatDecimal(1234567), b.formatDecimal(1234567));
      expect(a.formatTimeOfDay(const TimeOfDay(hour: 9, minute: 5)),
          b.formatTimeOfDay(const TimeOfDay(hour: 9, minute: 5)));
    });

    test('Cupertino and Widgets match Flutter for $locale', () async {
      final a = await ours<CupertinoLocalizations>().load(locale);
      final b = await GlobalCupertinoLocalizations.delegate.load(locale);
      expect(a.runtimeType, b.runtimeType);
      expect(a.datePickerMediumDate(DateTime(2026, 12, 9)),
          b.datePickerMediumDate(DateTime(2026, 12, 9)));
      expect(a.copyButtonLabel, b.copyButtonLabel);
      final w = await ours<WidgetsLocalizations>().load(locale);
      final v = await GlobalWidgetsLocalizations.delegate.load(locale);
      expect(w.runtimeType, v.runtimeType);
      expect(w.textDirection, v.textDirection);
    });
  }

  test('only English and Indonesian', () {
    expect(ours<MaterialLocalizations>().isSupported(const Locale('id')), isTrue);
    expect(ours<MaterialLocalizations>().isSupported(const Locale('fr')), isFalse);
  });
}
