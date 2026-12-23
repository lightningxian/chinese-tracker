import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/session/preview_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/shell_tabs.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/first_load.dart';
import '../../../core/widgets/shell_nested_page.dart';
import '../../../l10n/l10n.dart';
import '../../../services/auth_service.dart';
import '../../../services/preview_service.dart';
import 'preview_view_model.dart';
import 'view_as_button.dart';

/// People → Preview (owner 2026-12-22): the admin's own sample students,
/// teachers and parents, to see the app the way they see it. A real person is opened from
/// their profile page ([ViewAsButton]).
class PreviewPage extends StatefulWidget {
  const PreviewPage({super.key, this.embedded = false, this.service});

  final bool embedded;

  /// Tests give their own; null = the server.
  final PreviewService? service;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  late final PreviewViewModel _vm = PreviewViewModel(
    adminUid: context.read<AuthService>().appUser?.uid ?? '',
    service: widget.service ?? context.read<PreviewService>(),
  )..start();

  /// The account whose Open was pressed: its button turns.
  String? _opening;

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _say(String? error) {
    if (error == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error), backgroundColor: AppColors.error),
    );
  }

  Future<void> _open(PreviewAccount a) async {
    setState(() => _opening = a.id);
    await openPreview(
      context,
      accountId: a.id,
      level: a.kind == PreviewKind.student ? _vm.levelOf(a) : null,
      childLevels:
          a.kind == PreviewKind.parent ? _vm.pickedLevels : const {},
    );
    if (mounted) setState(() => _opening = null);
  }

  Future<void> _add(PreviewKind kind) async {
    final draft = await showDialog<_NewAccount>(
      context: context,
      builder: (_) => CloseOnAddressChange(child: _AddDialog(kind: kind)),
    );
    if (draft == null) return;
    _say(await _vm.add(
      kind: kind,
      name: draft.name,
      nameChinese: draft.nameChinese,
      level: draft.level,
    ));
  }

  Future<void> _remove(PreviewAccount a) async {
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => CloseOnAddressChange(
        child: AlertDialog(
          content: Text(l.previewRemoveConfirm(a.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.previewRemove),
            ),
          ],
        ),
      ),
    );
    if (yes == true) _say(await _vm.remove(a.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Read here, not in the ListenableBuilder: Provider watches this page.
    final switching = context.watch<PreviewSession>().busy;
    return ShellNestedPage(
      embedded: widget.embedded,
      title: l.previewTitle,
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l.previewIntro,
                      style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    ..._body(l, switching),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(AppLocalizations l, bool switching) {
    final accounts = _vm.accounts;
    if (accounts == null) {
      return [
        if (_vm.loadError case final error?)
          Text(error, style: TextStyle(color: AppColors.error))
        else
          const LoadingBlock(height: 88, lines: 2),
      ];
    }
    final empty = accounts.isEmpty;
    return [
      if (empty) ...[
        Text(
          l.previewEmpty,
          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
        ),
        const SizedBox(height: 16),
      ],
      for (final a in accounts)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _AccountCard(
            key: ValueKey(a.id),
            account: a,
            level: _vm.levelOf(a),
            // What the sample parent has for children.
            note: a.kind != PreviewKind.parent
                ? ''
                : accounts.any((x) => x.kind == PreviewKind.student)
                    ? l.previewParentChildren
                    : l.previewParentNoChild,
            onLevel: (v) => _vm.setLevel(a, v),
            opening: _opening == a.id,
            removing: _vm.isRemoving(a.id),
            // One switch at a time, and none on an account being removed.
            onOpen: switching || _opening != null || _vm.isRemoving(a.id)
                ? null
                : () => _open(a),
            onRemove: switching || _opening != null || _vm.isRemoving(a.id)
                ? null
                : () => _remove(a),
          ),
        ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final kind in PreviewKind.values)
            // The first thing to do on an empty page: two large buttons.
            if (empty)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  minimumSize: const Size(240, 60),
                ),
                onPressed: _vm.canAdd ? () => _add(kind) : null,
                icon: Icon(_iconOf(kind)),
                label: Text(_addLabel(l, kind)),
              )
            else
              OutlinedButton.icon(
                onPressed: _vm.canAdd ? () => _add(kind) : null,
                icon: const Icon(Icons.add, size: 18),
                label: Text(_addLabel(l, kind)),
              ),
          if (_vm.adding)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      if (_vm.atLimit) ...[
        const SizedBox(height: 8),
        Text(
          l.previewLimit(PreviewService.maxAccounts),
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    ];
  }
}

IconData _iconOf(PreviewKind kind) => switch (kind) {
      PreviewKind.student => Icons.school_outlined,
      PreviewKind.teacher => Icons.co_present_outlined,
      PreviewKind.parent => Icons.family_restroom_outlined,
    };

String _addLabel(AppLocalizations l, PreviewKind kind) => switch (kind) {
      PreviewKind.student => l.previewAddStudent,
      PreviewKind.teacher => l.previewAddTeacher,
      PreviewKind.parent => l.previewAddParent,
    };

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    super.key,
    required this.account,
    required this.level,
    required this.note,
    required this.onLevel,
    required this.opening,
    required this.removing,
    required this.onOpen,
    required this.onRemove,
  });

  final PreviewAccount account;
  final String level;

  /// A line under the role; empty = none.
  final String note;
  final ValueChanged<String> onLevel;
  final bool opening;
  final bool removing;
  final VoidCallback? onOpen;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final student = account.kind == PreviewKind.student;
    return AppCard(
      padding: const EdgeInsets.all(16),
      // The buttons go under the name when a phone has no room beside it.
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconOf(account.kind), color: AppColors.teal),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        account.name,
                        if (account.nameChinese.isNotEmpty) account.nameChinese,
                      ].join('  '),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    Text(
                      switch (account.kind) {
                        PreviewKind.student => l.adminUsersRoleStudent,
                        PreviewKind.teacher => l.adminUsersRoleTeacher,
                        PreviewKind.parent => l.adminUsersRoleParent,
                      },
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                    if (note.isNotEmpty)
                      Text(
                        note,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (student) ...[
                SizedBox(
                  width: 120,
                  child: _LevelField(
                    value: level,
                    onChanged: onOpen == null ? null : onLevel,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: FilledButton(
                  onPressed: onOpen,
                  child: opening
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l.previewOpen),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: l.previewRemove,
                onPressed: onRemove,
                icon: removing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LevelField extends StatelessWidget {
  const _LevelField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: AppConstants.hskLevels.contains(value)
            ? value
            : AppConstants.hskLevels.first,
        isDense: true,
        decoration: InputDecoration(
          labelText: context.l10n.commonHskLevel,
          isDense: true,
        ),
        items: [
          for (final level in AppConstants.hskLevels)
            DropdownMenuItem(value: level, child: Text(level)),
        ],
        onChanged: onChanged == null ? null : (v) => onChanged!(v ?? value),
      );
}

typedef _NewAccount = ({String name, String nameChinese, String level});

/// Name (the default when left empty), Chinese name (a parent has none) and,
/// for a student, the level.
class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.kind});

  final PreviewKind kind;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  late final _name = TextEditingController(
      text: switch (widget.kind) {
    PreviewKind.student => 'Admin Student',
    PreviewKind.teacher => 'Admin Teacher',
    PreviewKind.parent => 'Admin Parent',
  });
  final _chinese = TextEditingController();
  String _level = AppConstants.hskLevels.first;

  @override
  void dispose() {
    _name.dispose();
    _chinese.dispose();
    super.dispose();
  }

  void _done() => Navigator.of(context).pop<_NewAccount>((
        name: _name.text.trim(),
        nameChinese: _chinese.text.trim(),
        level: widget.kind == PreviewKind.student ? _level : '',
      ));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final student = widget.kind == PreviewKind.student;
    return AlertDialog(
      title: Text(_addLabel(l, widget.kind)),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              // The server takes at most 60 characters.
              TextField(
                controller: _name,
                maxLength: 60,
                decoration: InputDecoration(labelText: l.previewName, counterText: ''),
              ),
              if (widget.kind != PreviewKind.parent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _chinese,
                  maxLength: 60,
                  decoration: InputDecoration(
                      labelText: l.identityNameChineseOptional, counterText: ''),
                  onSubmitted: (_) => _done(),
                ),
              ],
              if (student) ...[
                const SizedBox(height: 12),
                _LevelField(
                  value: _level,
                  onChanged: (v) => setState(() => _level = v),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(onPressed: _done, child: Text(l.commonSave)),
      ],
    );
  }
}
