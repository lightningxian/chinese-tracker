import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/session/preview_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/load_errors.dart';
import '../../../l10n/l10n.dart';
import '../../../models/app_user.dart';

/// Opens a preview from an admin page and comes back to that page. When it
/// cannot open, the page stays and says why.
Future<void> openPreview(
  BuildContext context, {
  String? accountId,
  String? viewUid,
  String? level,
  Map<String, String> childLevels = const {},
}) async {
  final session = context.read<PreviewSession>();
  if (session.busy) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await session.open(
      accountId: accountId,
      viewUid: viewUid,
      level: level,
      childLevels: childLevels,
      returnTo: GoRouterState.of(context).uri.toString(),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.error),
    );
  }
}

/// "View as this student / teacher / parent" on a real person's profile page
/// (owner 2026-12-22), for admins only. [canView] is the same rule as
/// `previewableRole` in functions/shared.js.
class ViewAsButton extends StatefulWidget {
  const ViewAsButton({super.key, required this.user});

  final AppUser user;

  static bool canView(AppUser u) =>
      u.active &&
      (u.isTeacher ||
          u.isParent ||
          // No status = an account from before approvals: approved.
          (u.isStudent && const {'', AppUser.statusActive}.contains(u.status ?? '')));

  @override
  State<ViewAsButton> createState() => _ViewAsButtonState();
}

class _ViewAsButtonState extends State<ViewAsButton> {
  bool _opening = false;

  Future<void> _open() async {
    setState(() => _opening = true);
    await openPreview(context, viewUid: widget.user.uid);
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return OutlinedButton.icon(
      onPressed: _opening ? null : _open,
      icon: _opening
          ? const SizedBox(
              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.visibility_outlined, size: 18),
      label: Text(widget.user.isTeacher
          ? l.previewViewAsTeacher
          : widget.user.isParent
              ? l.previewViewAsParent
              : l.previewViewAsStudent),
    );
  }
}
