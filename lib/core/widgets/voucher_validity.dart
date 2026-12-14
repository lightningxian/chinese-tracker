import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/student_class_term.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';

/// Owner 2026-12-14: a voucher's validity starts on the first class the
/// student attends. Until then it has no deadline and shows "60 days from
/// the first class" in place of a date.
String voucherUntilText(AppLocalizations l, StudentClassTerm t) =>
    t.waitsForFirstClass
        ? l.voucherFromFirstClass(t.validDays)
        : t.deadlineDate.isEmpty
            ? '—'
            : AppDates.isoDay(t.deadlineDate);

/// "Start at the first class": on = no deadline yet (the server sets it when
/// that class is closed), off = the staff member types the dates.
class FirstClassSwitch extends StatelessWidget {
  const FirstClassSwitch({
    super.key,
    required this.value,
    required this.days,
    required this.onChanged,
  });

  final bool value;
  final int days;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(l.voucherStartFirstClass),
      subtitle: Text(
        l.voucherStartFirstClassHelp(days),
        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      ),
    );
  }
}
