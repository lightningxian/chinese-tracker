import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/first_load.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/class_session.dart';
import '../../services/firestore_service.dart';

/// The classes on the Class page, sorted into its three lists.
class LiveClassGroups {
  const LiveClassGroups(this.now, this.later, this.toConclude);

  /// Started, not ended, not concluded.
  final List<ClassSession> now;

  /// Today, not started yet.
  final List<ClassSession> later;

  /// Ended but not concluded (oldest first, so the backlog is cleared in order).
  final List<ClassSession> toConclude;

  static LiveClassGroups of(List<ClassSession> sessions, String todayKey) {
    final now = <ClassSession>[];
    final later = <ClassSession>[];
    final toConclude = <ClassSession>[];
    for (final s in sessions) {
      if (s.isClosedOrCancelled) continue;
      if (s.hasEnded) {
        toConclude.add(s);
      } else if (s.hasStarted) {
        now.add(s);
      } else if (s.sessionDate == todayKey) {
        later.add(s);
      }
    }
    int byTime(ClassSession a, ClassSession b) {
      final d = a.sessionDate.compareTo(b.sessionDate);
      return d != 0 ? d : a.startMinutes.compareTo(b.startMinutes);
    }

    now.sort(byTime);
    later.sort(byTime);
    toConclude.sort(byTime);
    return LiveClassGroups(now, later, toConclude);
  }
}

/// Owner 2026-12-16: "a separate tab in classes called Class, inside is
/// just list of active class, and class that need to be concluded". A
/// class opens its page, where the admin checks the students and concludes.
class AdminLiveClassesPage extends StatefulWidget {
  const AdminLiveClassesPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<AdminLiveClassesPage> createState() => _AdminLiveClassesPageState();
}

class _AdminLiveClassesPageState extends State<AdminLiveClassesPage> {
  late final Stream<List<ClassSession>> _sessions =
      context.read<FirestoreService>().watchClassesToFollow();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Classes start and end by the clock: sort them again every minute.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open(ClassSession s) => context.push('/admin/session/${s.id}');

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ShellNestedPage(
      embedded: widget.embedded,
      title: l.liveClassesTitle,
      child: StreamBuilder<List<ClassSession>>(
        stream: _sessions,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(friendlyError(snap.error),
                  style: TextStyle(color: AppColors.error)),
            );
          }
          if (snap.firstLoad) {
            return const Center(child: CircularProgressIndicator());
          }
          final groups = LiveClassGroups.of(
            snap.data ?? const [],
            FirestoreService.sessionDateKey(DateTime.now()),
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                children: [
                  _Section(
                    icon: Icons.play_circle_outline,
                    title: l.liveClassesNow,
                    count: groups.now.length,
                    empty: l.liveClassesNone,
                    children: [
                      for (final s in groups.now)
                        _ClassTile(
                            session: s, onTap: () => _open(s), now: true),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _Section(
                    icon: Icons.fact_check_outlined,
                    title: l.liveClassesToConclude,
                    count: groups.toConclude.length,
                    help: groups.toConclude.isEmpty
                        ? null
                        : l.liveClassesToConcludeHelp,
                    empty: l.liveClassesAllConcluded,
                    alert: groups.toConclude.isNotEmpty,
                    children: [
                      for (final s in groups.toConclude)
                        _ClassTile(
                            session: s, onTap: () => _open(s), conclude: true),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _Section(
                    icon: Icons.schedule,
                    title: l.liveClassesLater,
                    count: groups.later.length,
                    empty: l.liveClassesNoneLater,
                    children: [
                      for (final s in groups.later)
                        _ClassTile(session: s, onTap: () => _open(s)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.count,
    required this.empty,
    required this.children,
    this.help,
    this.alert = false,
  });

  final IconData icon;
  final String title;
  final int count;
  final String empty;
  final String? help;
  final bool alert;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final color = alert ? AppColors.chipAmberFg : AppColors.navy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text('$title ($count)',
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16, color: color)),
          ],
        ),
        if (help != null) ...[
          const SizedBox(height: 4),
          Text(help!,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: 10),
        if (children.isEmpty)
          Text(empty, style: TextStyle(color: AppColors.textSecondary))
        else
          for (final c in children)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: c),
      ],
    );
  }
}

class _ClassTile extends StatelessWidget {
  const _ClassTile({
    required this.session,
    required this.onTap,
    this.now = false,
    this.conclude = false,
  });

  final ClassSession session;
  final VoidCallback onTap;
  final bool now;
  final bool conclude;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = session;
    final today = FirestoreService.sessionDateKey(DateTime.now());
    final when = [
      if (s.sessionDate != today) AppDates.isoDay(s.sessionDate),
      s.timeRangeLabel,
      if ((s.room ?? '').isNotEmpty) s.room!,
    ].join(' · ');
    String clock(int m) =>
        '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    s.sessionTitle.isEmpty
                        ? l.classDetailTitle
                        : s.sessionTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(when,
                    style: TextStyle(
                        fontSize: 12.5, color: AppColors.textSecondary)),
                if (s.teachersLabel.isNotEmpty)
                  Text(s.teachersLabel,
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                        label: l.liveClassesStudents(s.bookedCount),
                        color: AppColors.navy),
                    if (now)
                      StatusPill(
                          label: l.liveClassesEndsIn(clock(s.endMinutes)),
                          color: AppColors.success),
                  ],
                ),
              ],
            ),
          ),
          if (conclude)
            FilledButton(onPressed: onTap, child: Text(l.liveClassesConclude))
          else
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
