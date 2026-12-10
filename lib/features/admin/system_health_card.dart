import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../l10n/l10n.dart';

/// Error alerts (2026-12-10): one line per background job from its
/// heartbeat (`system_health/{job}`, written by the functions'
/// scheduledJob) and the daily check's summary (`system_health/_summary`).
class SystemHealthCard extends StatefulWidget {
  const SystemHealthCard({super.key});

  @override
  State<SystemHealthCard> createState() => _SystemHealthCardState();
}

class _SystemHealthCardState extends State<SystemHealthCard> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection('system_health')
          .snapshots()
          .noticeErrors('system health');
  bool _checking = false;

  Future<void> _checkNow() async {
    setState(() => _checking = true);
    try {
      await FirebaseFunctions.instance
          .httpsCallable('checkSystemHealth')
          .call<dynamic>({});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  static DateTime? _at(Object? v) => v is Timestamp ? v.toDate() : null;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          final header = Row(
            children: [
              Icon(Icons.monitor_heart_outlined, color: AppColors.navy),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.systemHealthTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              if (_checking)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                TextButton.icon(
                  onPressed: _checkNow,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(l.systemHealthCheckNow),
                ),
            ],
          );
          if (snap.hasError) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                Text(friendlyError(snap.error),
                    style: TextStyle(color: AppColors.error)),
              ],
            );
          }
          if (!snap.hasData) {
            return Column(children: [
              header,
              const Padding(
                padding: EdgeInsets.all(12),
                child: LinearProgressIndicator(),
              ),
            ]);
          }
          final docs = snap.data!.docs;
          final summary = docs
              .where((d) => d.id == '_summary')
              .map((d) => d.data())
              .firstOrNull;
          final jobs = docs.where((d) => d.id != '_summary').toList()
            ..sort((a, b) => (a.data()['label'] as String? ?? a.id)
                .compareTo(b.data()['label'] as String? ?? b.id));
          final problems =
              (summary?['problems'] as List?)?.cast<String>() ?? const [];
          final checkedAt = _at(summary?['checkedAt']);
          // A job that failed after the last check counts at once.
          final failingNow =
              jobs.where((d) => _JobRow.isFailing(d.data())).length;
          final count =
              problems.length > failingNow ? problems.length : failingNow;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              const SizedBox(height: 4),
              Text(l.systemHealthIntro,
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
              const SizedBox(height: 10),
              if (summary != null)
                Text(
                  [
                    count == 0
                        ? l.systemHealthAllGood
                        : l.systemHealthProblems(count),
                    if (checkedAt != null)
                      l.systemHealthChecked(AppDates.dayTime(checkedAt)),
                  ].join(' · '),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: count == 0 ? AppColors.success : AppColors.error,
                  ),
                ),
              for (final p in problems)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('• $p', style: TextStyle(color: AppColors.error)),
                ),
              const SizedBox(height: 8),
              for (final d in jobs) _JobRow(data: d.data(), fallbackName: d.id),
            ],
          );
        },
      ),
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({required this.data, required this.fallbackName});

  final Map<String, dynamic> data;
  final String fallbackName;

  /// The last run failed (no success since).
  static bool isFailing(Map<String, dynamic> data) {
    final ok = _SystemHealthCardState._at(data['lastOkAt']);
    final failed = _SystemHealthCardState._at(data['lastErrorAt']);
    return failed != null && (ok == null || failed.isAfter(ok));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ok = _SystemHealthCardState._at(data['lastOkAt']);
    final failed = _SystemHealthCardState._at(data['lastErrorAt']);
    final failing = isFailing(data);
    final detail = failing
        ? l.systemHealthFailed(
            AppDates.dayTime(failed!), data['lastError'] as String? ?? '')
        : ok != null
            ? l.systemHealthLastOk(AppDates.dayTime(ok))
            : l.systemHealthNoRun;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            failing ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: failing ? AppColors.error : AppColors.success,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data['label'] as String? ?? fallbackName,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(detail,
                    style: TextStyle(
                        color: failing
                            ? AppColors.error
                            : AppColors.textSecondary,
                        fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
