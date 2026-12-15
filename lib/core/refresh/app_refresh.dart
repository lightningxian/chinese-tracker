import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Owner 2026-12-15: one Refresh button in the top bar, beside Find, in
/// place of the small refresh buttons under every list. Pressing it bumps
/// [tick]; every paged list ([PagedController]) and the admin Reports read
/// their data again. Lists fed by live streams are always up to date and
/// need nothing. Anything else that reads once can listen to [tick].
abstract final class AppRefresh {
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static void run() => tick.value++;
}

/// The top-bar button: an outlined "Refresh" beside Find on wide screens,
/// an icon on phones.
class AppRefreshButton extends StatelessWidget {
  const AppRefreshButton({super.key, this.compact = false, this.iconColor});

  final bool compact;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.pagingRefresh;
    if (compact) {
      return IconButton(
        icon: Icon(Icons.refresh, color: iconColor ?? AppColors.navy),
        tooltip: label,
        onPressed: AppRefresh.run,
      );
    }
    return OutlinedButton.icon(
      onPressed: AppRefresh.run,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        side: BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 36),
      ),
      icon: const Icon(Icons.refresh, size: 18),
      label: Text(label),
    );
  }
}
