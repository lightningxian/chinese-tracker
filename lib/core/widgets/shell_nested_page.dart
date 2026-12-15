import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Wraps a page that can render either standalone (with [Scaffold]) or embedded
/// inside [AppShellScaffold] without duplicating app bars.
class ShellNestedPage extends StatelessWidget {
  const ShellNestedPage({
    super.key,
    required this.embedded,
    required this.title,
    required this.child,
    this.actions = const [],
    this.floatingActionButton,
  });

  final bool embedded;
  final String title;
  final Widget child;
  final List<Widget> actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return Scaffold(
        backgroundColor: AppColors.surface,
        floatingActionButton: floatingActionButton,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Owner 2026-12-15 ("looks weird, make it more uniform"): the
            // buttons sit on the page itself, lined up with the content
            // below, not in a darker strip with a line under it.
            if (actions.isNotEmpty)
              Material(
                color: AppColors.surface,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  alignment: Alignment.centerRight,
                  // Owner 2026-12-01: on a phone the buttons wrap onto a
                  // second line instead of running off the screen.
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final a in actions)
                        if (a is! SizedBox) a,
                    ],
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: floatingActionButton,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.navy,
        elevation: 0,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          // maybePop: an editor's DiscardGuard may ask first.
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          ...actions,
          const SizedBox(width: 8),
        ],
      ),
      body: child,
    );
  }
}
