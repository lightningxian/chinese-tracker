import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A page title with its buttons (owner 2026-12-01: right size on every
/// device). Wide: title left, buttons right on one line. Narrow (the buttons
/// would not fit beside the title): title on its own line, buttons wrapping
/// underneath.
class PageHeaderBar extends StatelessWidget {
  const PageHeaderBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.narrowBelow = 720,
  });

  final String title;
  final List<Widget> actions;

  /// Width under which the buttons go under the title.
  final double narrowBelow;

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.navy,
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (actions.isEmpty) return titleText;
        if (box.maxWidth >= narrowBelow) {
          return Row(
            children: [
              Expanded(child: titleText),
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                actions[i],
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleText,
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        );
      },
    );
  }
}
