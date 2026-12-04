import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Owner 2026-12-04: tells who registers (or the admin) that the account
/// starts with the default password and a new one is chosen at sign-in.
class DefaultPasswordNote extends StatelessWidget {
  const DefaultPasswordNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.chipAmberBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.key_outlined, color: AppColors.chipAmberFg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: AppColors.chipAmberFg, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
