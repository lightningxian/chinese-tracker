import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../constants/build_flags.dart';
import '../theme/app_theme.dart';

/// 2026-12-11 (PLAN note 7): the app version on every profile tab, so a
/// report from a phone says which build it came from. The deploy scripts
/// pass `APP_VERSION` ("0.1.75 (912)"); a local run has none and shows
/// nothing.
class AppVersionNote extends StatelessWidget {
  const AppVersionNote({super.key});

  @override
  Widget build(BuildContext context) {
    if (BuildFlags.appVersion.isEmpty) return const SizedBox.shrink();
    return Center(
      child: Text(
        context.l10n.appVersionLabel(BuildFlags.appVersion),
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
    );
  }
}
