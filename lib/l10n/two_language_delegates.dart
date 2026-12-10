import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import 'generated/app_localizations.dart';

/// Build 10 (2026-12-10): the app speaks English and Indonesian only.
/// Flutter's `GlobalMaterialLocalizations.delegate` (and the Cupertino and
/// Widgets ones) pick the class for the locale at run time, so the web build
/// carried the built-in texts of about 80 languages (~390 KB). These build
/// the same English / Indonesian classes the same way, and nothing else.
/// The date data for both languages is set up in main.dart
/// (`initializeDateFormatting('id')`; English is built into intl).
const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  _MaterialDelegate(),
  _CupertinoDelegate(),
  _WidgetsDelegate(),
];

bool _supported(Locale l) => l.languageCode == 'en' || l.languageCode == 'id';

String _lang(Locale l) => l.languageCode == 'id' ? 'id' : 'en';

class _MaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialDelegate();

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    final lang = _lang(locale);
    final fullYear = DateFormat.y(lang);
    final compactDate = DateFormat.yMd(lang);
    final shortDate = DateFormat.yMMMd(lang);
    final mediumDate = DateFormat.MMMEd(lang);
    final longDate = DateFormat.yMMMMEEEEd(lang);
    final yearMonth = DateFormat.yMMMM(lang);
    final shortMonthDay = DateFormat.MMMd(lang);
    final decimal = NumberFormat.decimalPattern(lang);
    final twoDigits = NumberFormat('00', lang);
    return SynchronousFuture<MaterialLocalizations>(lang == 'id'
        ? MaterialLocalizationId(
            fullYearFormat: fullYear,
            compactDateFormat: compactDate,
            shortDateFormat: shortDate,
            mediumDateFormat: mediumDate,
            longDateFormat: longDate,
            yearMonthFormat: yearMonth,
            shortMonthDayFormat: shortMonthDay,
            decimalFormat: decimal,
            twoDigitZeroPaddedFormat: twoDigits,
          )
        : MaterialLocalizationEn(
            fullYearFormat: fullYear,
            compactDateFormat: compactDate,
            shortDateFormat: shortDate,
            mediumDateFormat: mediumDate,
            longDateFormat: longDate,
            yearMonthFormat: yearMonth,
            shortMonthDayFormat: shortMonthDay,
            decimalFormat: decimal,
            twoDigitZeroPaddedFormat: twoDigits,
          ));
  }

  @override
  bool shouldReload(_MaterialDelegate old) => false;
}

class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    final lang = _lang(locale);
    final fullYear = DateFormat.y(lang);
    final day = DateFormat.d(lang);
    final weekday = DateFormat.E(lang);
    final mediumDate = DateFormat.MMMEd(lang);
    final hour = DateFormat('HH', lang);
    final minute = DateFormat.m(lang);
    final twoDigitMinute = DateFormat('mm', lang);
    final second = DateFormat.s(lang);
    final decimal = NumberFormat.decimalPattern(lang);
    return SynchronousFuture<CupertinoLocalizations>(lang == 'id'
        ? CupertinoLocalizationId(
            fullYearFormat: fullYear,
            dayFormat: day,
            weekdayFormat: weekday,
            mediumDateFormat: mediumDate,
            singleDigitHourFormat: hour,
            singleDigitMinuteFormat: minute,
            doubleDigitMinuteFormat: twoDigitMinute,
            singleDigitSecondFormat: second,
            decimalFormat: decimal,
          )
        : CupertinoLocalizationEn(
            fullYearFormat: fullYear,
            dayFormat: day,
            weekdayFormat: weekday,
            mediumDateFormat: mediumDate,
            singleDigitHourFormat: hour,
            singleDigitMinuteFormat: minute,
            doubleDigitMinuteFormat: twoDigitMinute,
            singleDigitSecondFormat: second,
            decimalFormat: decimal,
          ));
  }

  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}

class _WidgetsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _WidgetsDelegate();

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture<WidgetsLocalizations>(_lang(locale) == 'id'
          ? const WidgetsLocalizationId()
          : const WidgetsLocalizationEn());

  @override
  bool shouldReload(_WidgetsDelegate old) => false;
}
