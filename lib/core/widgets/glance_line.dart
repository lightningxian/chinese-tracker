import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One line of a short overview card: icon, a sentence and at most one
/// button. Used by the parent's at-a-glance card and the student's Today
/// card.
class GlanceLine extends StatelessWidget {
  const GlanceLine({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.filledAction = false,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool filledAction;

  /// Opens the thing the line is about; the line then shows an arrow.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14.5)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12.5)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            filledAction
                ? FilledButton(onPressed: onAction, child: Text(actionLabel!))
                : OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
          if (onTap != null)
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
    return onTap == null ? line : InkWell(onTap: onTap, child: line);
  }
}
