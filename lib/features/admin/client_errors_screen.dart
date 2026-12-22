import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/session/active_firebase.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../services/error_reporter.dart';
import '../../core/utils/load_errors.dart';
import 'system_health_card.dart';

/// Owner 2026-12-01: the newest errors the app met on people's devices
/// (`client_errors`, written by [ErrorReporter]). Admins read and clear them.
class ClientErrorsScreen extends StatelessWidget {
  const ClientErrorsScreen({super.key, this.embedded = false});

  final bool embedded;

  static const _shown = 50;

  Query<Map<String, dynamic>> get _query => ActiveFirebase.firestore
      .collection(ErrorReporter.collection)
      .orderBy('createdAt', descending: true)
      .limit(_shown);

  Future<void> _clear(BuildContext context, List<QueryDocumentSnapshot> docs) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.clientErrorsClearTitle),
        content: Text(l.clientErrorsClearBody(docs.length)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.commonCancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.clientErrorsClear),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final batch = ActiveFirebase.firestore.batch();
    for (final d in docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ShellNestedPage(
      embedded: embedded,
      title: l.clientErrorsTitle,
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _query.snapshots().noticeErrors(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(friendlyError(snap.error), style: TextStyle(color: AppColors.error)),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SystemHealthCard(),
              const SizedBox(height: 20),
              Text(l.clientErrorsIntro, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
              const SizedBox(height: 12),
              if (docs.isEmpty)
                AppCard(child: Text(l.clientErrorsNone))
              else ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _clear(context, docs),
                    icon: Icon(Icons.delete_sweep_outlined, color: AppColors.error),
                    label: Text(l.clientErrorsClear, style: TextStyle(color: AppColors.error)),
                  ),
                ),
                for (final d in docs) _ErrorCard(data: d.data()),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final at = (data['createdAt'] as Timestamp?)?.toDate();
    final when = at == null ? '' : DateFormat('d MMM yyyy HH:mm').format(at);
    final meta = [
      when,
      if ((data['email'] as String? ?? '').isNotEmpty) data['email'] as String,
      if ((data['page'] as String? ?? '').isNotEmpty) data['page'] as String,
      data['platform'] as String? ?? '',
    ].where((s) => s.isNotEmpty).join(' · ');
    final stack = data['stack'] as String? ?? '';
    final where = data['where'] as String? ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          shape: const Border(),
          title: Text(
            data['message'] as String? ?? '',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          subtitle: Text(meta, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (where.isNotEmpty)
              Text(where, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            if (stack.isNotEmpty)
              SelectableText(stack,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
