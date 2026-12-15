import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../constants/build_flags.dart';
import '../theme/app_theme.dart';
import '../update/app_update.dart';
import '../utils/load_errors.dart';

/// 2026-12-11 (PLAN note 7): the app version on every profile tab, so a
/// report from a phone says which build it came from. The deploy scripts
/// pass `APP_VERSION` ("0.1.75 (912)"); a local run has none and shows
/// nothing. Owner 2026-12-15: with a **Check for updates** button (web and
/// Android); a newer build shows the update bar at the top.
class AppVersionNote extends StatefulWidget {
  const AppVersionNote({super.key});

  @override
  State<AppVersionNote> createState() => _AppVersionNoteState();
}

class _AppVersionNoteState extends State<AppVersionNote> {
  bool _checking = false;

  Future<void> _check() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _checking = true);
    try {
      final info = await AppUpdateController.instance.check(manual: true);
      if (info == null) {
        messenger.showSnackBar(SnackBar(content: Text(l.updateNewest)));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('${l.updateCheckFailed} ${friendlyError(e)}'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (BuildFlags.appVersion.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Text(
            l.appVersionLabel(BuildFlags.appVersion),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        if (AppUpdateController.supported)
          Center(
            child: TextButton.icon(
              onPressed: _checking ? null : _check,
              icon: _checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.system_update_outlined, size: 18),
              label: Text(l.updateCheck),
            ),
          ),
      ],
    );
  }
}
