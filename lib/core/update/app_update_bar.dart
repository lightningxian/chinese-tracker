import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'app_update.dart';

/// A bar above every page when a newer build is out (owner 2026-12-15).
/// It sits above the router, so it uses no tooltips (there is no Overlay
/// here) and no Navigator.
class AppUpdateBar extends StatefulWidget {
  const AppUpdateBar({super.key, required this.child});

  final Widget child;

  @override
  State<AppUpdateBar> createState() => _AppUpdateBarState();
}

class _AppUpdateBarState extends State<AppUpdateBar> {
  final _c = AppUpdateController.instance;

  @override
  void initState() {
    super.initState();
    _c.start();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, child) {
        if (!_c.showsBar) return child!;
        return Column(
          children: [
            _bar(context),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: child!,
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _bar(BuildContext context) {
    final l = context.l10n;
    final info = _c.available!;
    final web = AppUpdateController.isWeb;
    final String text;
    final List<Widget> actions;
    switch (_c.stage) {
      case AppUpdateStage.downloading:
        // The server streams the APK without its size, so there is often
        // no percentage: a moving bar and a word on the wait instead of 0%.
        text = _c.progress > 0
            ? l.updateDownloading(_c.progress)
            : l.updateDownloadingWait;
        actions = const [];
      case AppUpdateStage.needsPermission:
        text = l.updateAllowHelp;
        actions = [
          TextButton(onPressed: _c.dismiss, child: Text(l.updateLater)),
          FilledButton(onPressed: _c.allowInstalls, child: Text(l.updateAllow)),
        ];
      case AppUpdateStage.installing:
        text = l.updateInstalling;
        actions = const [];
      case AppUpdateStage.notFinished:
        text = l.updateNotFinished;
        actions = [
          TextButton(
              onPressed: _c.openInBrowser, child: Text(l.updateTryBrowser)),
          FilledButton(onPressed: _c.update, child: Text(l.updateButton)),
        ];
      case AppUpdateStage.failed:
        text = l.updateFailed;
        actions = [
          TextButton(
              onPressed: _c.openInBrowser, child: Text(l.updateTryBrowser)),
          FilledButton(onPressed: _c.update, child: Text(l.updateButton)),
        ];
      case AppUpdateStage.idle:
        text = l.updateReady(info.version);
        actions = [
          TextButton(onPressed: _c.dismiss, child: Text(l.updateLater)),
          FilledButton(
            onPressed: _c.update,
            child: Text(web ? l.updateRefresh : l.updateButton),
          ),
        ];
    }
    return Material(
      color: AppColors.chipGreenBg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.system_update_outlined,
                          size: 20, color: AppColors.textPrimary),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(text,
                            style: TextStyle(color: AppColors.textPrimary)),
                      ),
                    ],
                  ),
                  Wrap(spacing: 8, children: actions),
                ],
              ),
              if (_c.stage == AppUpdateStage.downloading) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _c.progress > 0 ? _c.progress / 100 : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
