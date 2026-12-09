import 'package:intl/intl.dart';

/// One date style for every screen (UX review 2026-12-09): "9 Dec 2026",
/// with the weekday when it helps ("Wed, 9 Dec 2026"). The month name
/// follows the language switch (`Intl.defaultLocale`, set by
/// `LocaleController`). Keys, CSV files and queries keep `yyyy-MM-dd`.
class AppDates {
  AppDates._();

  /// "9 Dec 2026".
  static String day(DateTime d) => DateFormat('d MMM y').format(d);

  /// "Wed, 9 Dec 2026".
  static String dayWithWeekday(DateTime d) =>
      DateFormat('EEE, d MMM y').format(d);

  /// "9 Dec 2026, 14:05".
  static String dayTime(DateTime d) => DateFormat('d MMM y, HH:mm').format(d);

  /// A stored `yyyy-MM-dd` day shown as "9 Dec 2026"; anything else is
  /// returned as it is.
  static String isoDay(String iso) {
    final parsed = DateTime.tryParse(iso);
    return parsed == null ? iso : day(parsed);
  }
}
