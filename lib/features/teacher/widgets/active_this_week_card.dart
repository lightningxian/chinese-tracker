import 'package:flutter/material.dart';

import '../../../core/refresh/app_refresh.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import '../../admin/admin_dashboard_widgets.dart';

/// "Active this week" on the teacher dashboard. The number is counted by the
/// server with the query of the list it opens, so both follow one rule
/// (owner 2026-12-22: the Quiz and "My mistakes" are practice too). Read
/// once, and again on Refresh.
class ActiveThisWeekCard extends StatefulWidget {
  const ActiveThisWeekCard({super.key, required this.count, this.onTap});

  /// Null = it could not be read.
  final Future<int?> Function() count;
  final VoidCallback? onTap;

  @override
  State<ActiveThisWeekCard> createState() => _ActiveThisWeekCardState();
}

class _ActiveThisWeekCardState extends State<ActiveThisWeekCard>
    with AutomaticKeepAliveClientMixin {
  String _value = '…';

  // Scrolling away and back does not count again.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    AppRefresh.tick.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppRefresh.tick.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final n = await widget.count();
    if (mounted) setState(() => _value = n == null ? '—' : '$n');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AdminStatCard(
      label: context.l10n.teacherDashActiveThisWeek,
      value: _value,
      icon: Icons.trending_up,
      color: AppColors.teal,
      onTap: widget.onTap,
    );
  }
}
