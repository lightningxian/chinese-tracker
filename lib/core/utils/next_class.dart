import '../../l10n/l10n.dart';
import '../paging/date_range.dart';
import 'app_dates.dart';

/// When a class is: its Jakarta day (`yyyy-MM-dd`) and minutes of that day.
typedef ClassTime = ({String date, int start, int end});

/// The first of [classes] that has not ended yet, in Jakarta time. The
/// parent's at-a-glance card and the student's Today card both ask this.
T? nextClassOf<T>(
  Iterable<T> classes,
  ClassTime Function(T) timeOf, {
  DateTime? now,
}) {
  final j = (now ?? DateTime.now()).toUtc().add(DateRangeSel.jakartaOffset);
  final today = DateRangeSel.isoDay(j);
  final nowMinutes = j.hour * 60 + j.minute;
  T? next;
  ClassTime? at;
  for (final c in classes) {
    final t = timeOf(c);
    final day = t.date.compareTo(today);
    if (day < 0 || (day == 0 && t.end <= nowMinutes)) continue;
    if (at != null) {
      final byDay = t.date.compareTo(at.date);
      if (byDay > 0 || (byDay == 0 && t.start >= at.start)) continue;
    }
    next = c;
    at = t;
  }
  return next;
}

/// "Today", "Tomorrow" or "Tue, 23 Dec 2026" for a stored `yyyy-MM-dd` day.
String classDayLabel(AppLocalizations l, String iso, {DateTime? now}) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final j = (now ?? DateTime.now()).toUtc().add(DateRangeSel.jakartaOffset);
  if (iso == DateRangeSel.isoDay(j)) return l.parentGlanceToday;
  if (iso == DateRangeSel.isoDay(j.add(const Duration(days: 1)))) {
    return l.parentGlanceTomorrow;
  }
  return AppDates.dayWithWeekday(d);
}
