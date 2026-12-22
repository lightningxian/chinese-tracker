import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'preview_session.dart';

/// The bar above every page of a preview (owner 2026-12-22): who is on
/// screen, that nothing is changed, and the way back. It sits above the
/// router, so it uses no tooltips (there is no Overlay here) and no
/// Navigator.
class PreviewBar extends StatelessWidget {
  const PreviewBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<PreviewSession>();
    final info = session.current;
    if (info == null) return child;
    final l = context.l10n;
    return Column(
      children: [
        Material(
          color: AppColors.chipAmberBg,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: SizedBox(
                width: double.infinity,
                // The button goes under the text on a phone with big text.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_outlined,
                            size: 20, color: AppColors.textPrimary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            info.isSample
                                ? l.previewBar(info.label)
                                : l.previewBarViewing(info.label),
                            style: TextStyle(color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    FilledButton(
                      onPressed: session.busy ? null : session.close,
                      child: Text(l.previewBack),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            // Every page covers what was drawn before it for a screen
            // reader (its modal barrier). In a container of its own it
            // covers only its own part, and Back to admin can be found.
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}
