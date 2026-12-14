import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Two or three sister pages under one menu line ("Tests | Grades",
/// "Book a class | History"), as a bar at the top of the page.
class PageSwitch extends StatelessWidget {
  const PageSwitch({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final Map<int, String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        alignment: Alignment.centerLeft,
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (final e in labels.entries)
              ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {selected},
          onSelectionChanged: (v) => onChanged(v.first),
        ),
      );
}
