import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../l10n/l10n.dart';
import '../../models/class_session.dart';
import '../../services/class_service.dart';
import '../../services/timetable_service.dart' show clockOf;

/// "Moved from Tue, 23 Dec 2026, 16:00", with the old room when that changed
/// too; null for a class that was not moved.
String? movedFromText(AppLocalizations l, ClassSession s) {
  final from = s.movedFrom;
  if (!s.moved || from == null) return null;
  final d = DateTime.tryParse(from.date);
  final when = '${d == null ? from.date : AppDates.dayWithWeekday(d)}, '
      '${clockOf(from.startMinutes)}';
  final room = from.room.trim();
  // Back at its old place after its schedule went to another day.
  if (from.date == s.sessionDate &&
      from.startMinutes == s.startMinutes &&
      from.endMinutes == s.endMinutes &&
      room == (s.room ?? '').trim()) {
    return null;
  }
  return room.isEmpty || room == (s.room ?? '').trim()
      ? l.classMovedFrom(when)
      : l.classMovedFromRoom(when, room);
}

/// The reasons of a clash, one line each, in the app's language.
class ConflictList extends StatelessWidget {
  const ConflictList({super.key, required this.reasons});

  final List<ConflictReason> reasons;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final style = TextStyle(color: AppColors.error);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.classConflictTitle,
            style: style.copyWith(fontWeight: FontWeight.w700)),
        for (final r in reasons)
          Text('• ${r.words(indonesian: l.localeName == 'id')}', style: style),
      ],
    );
  }
}

/// Scrolls its page or dialog so [child] is seen when it appears, and again
/// when [about] changes: the reasons of a refused save stand at the end of a
/// long form, below the edge of the screen.
class ShowWhenItAppears extends StatefulWidget {
  const ShowWhenItAppears({super.key, required this.about, required this.child});

  final Object? about;
  final Widget child;

  @override
  State<ShowWhenItAppears> createState() => _ShowWhenItAppearsState();
}

class _ShowWhenItAppearsState extends State<ShowWhenItAppears> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(ShowWhenItAppears old) {
    super.didUpdateWidget(old);
    if (old.about != widget.about) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(context,
            duration: const Duration(milliseconds: 250),
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });

  @override
  Widget build(BuildContext context) => widget.child;
}
