import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Review 2026-12-14: while a live list is still on its way, a page must not
/// say "no vouchers" or "0 left". Ask [firstLoad] before any empty message.
extension FirstLoad on AsyncSnapshot<Object?> {
  /// Nothing has arrived yet: no value and no error.
  bool get firstLoad =>
      connectionState == ConnectionState.waiting && !hasData && !hasError;
}

/// A quiet grey bar in the place of a card that is still loading.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.height = 64, this.lines = 1});

  final double height;
  final int lines;

  @override
  Widget build(BuildContext context) => Semantics(
        label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < lines; i++)
              Container(
                height: height,
                margin: EdgeInsets.only(bottom: i == lines - 1 ? 0 : 8),
                decoration: BoxDecoration(
                  color: AppColors.border.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
          ],
        ),
      );
}
