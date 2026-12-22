import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/paging/date_range.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/exercise_utils.dart';
import '../../core/utils/load_errors.dart';
import '../../core/utils/progress_utils.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/contact_centre_button.dart';
import '../../core/widgets/exercise_widgets.dart';
import '../../core/widgets/first_load.dart';
import '../../core/widgets/live_values.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/exercise_mistakes.dart';
import '../../models/exercise_result.dart';
import '../../models/lesson.dart';
import '../../models/student_assigned_exercise.dart';
import '../../models/student_class_term.dart';
import '../../models/student_progress.dart';
import '../../services/firestore_service.dart';
import '../../services/timetable_service.dart';
import '../announcements/announcements.dart';
import '../timetable/student_sessions_section.dart';
import 'widgets/today_card.dart';

/// Student home, kept to about one screen: the greeting, the Today card (my
/// next class and one thing to do now), three tiles (sessions left,
/// exercises done with the streak, average score), "Continue learning" with
/// the other homework and the next lesson, the open class sessions, and the
/// links to Grades and Materials. Finished exercises live in Progress ›
/// Exercises.
class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({
    super.key,
    required this.student,
    required this.contentOwnerId,
    this.onOpenTab,
  });

  final AppUser student;
  final String contentOwnerId;

  /// Switches the shell to another tab (1 classes, 2 exercises, 3 progress).
  final void Function(int index)? onOpenTab;

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();
    final uid = student.uid;
    return LiveValues(
      key: ValueKey('student-home-$uid-$contentOwnerId'),
      streams: {
        'results': () => firestore.watchStudentExerciseResults(uid),
        'assigned': () => firestore.watchAssignedExercisesForStudent(uid),
        'mistakes': () => firestore.watchExerciseMistakes(uid),
        'terms': () => firestore.watchStudentClassTerms(uid),
        'lessons': () => firestore.watchLessons(contentOwnerId),
        'progress': () => firestore.watchStudentProgress(uid),
        // As the parent's card: also the classes staff put the student on.
        'visits': () => firestore.watchStudentAttendance(uid),
        // The timetable, for the room and a class that was cancelled.
        'sessions': () => TimetableService()
            .watchUpcoming(DateRangeSel.isoDay(DateRangeSel.jakartaToday())),
      },
      builder: (context, live) => StudentHomeView(
        student: student,
        live: live,
        remainingSessions: firestore.totalRemainingClassSessions,
        onOpenTab: onOpenTab,
        // Owner 2026-11-23: announcements (closed days, news).
        announcements: const AnnouncementBanner(role: 'student'),
        // Build 6: book the centre's sessions through the functions.
        sessions: StudentSessionsSection(studentId: uid),
      ),
    );
  }
}

/// The page itself, from the lists in [live].
class StudentHomeView extends StatelessWidget {
  const StudentHomeView({
    super.key,
    required this.student,
    required this.live,
    required this.remainingSessions,
    required this.onOpenTab,
    required this.announcements,
    required this.sessions,
  });

  final AppUser student;
  final LiveSnapshot live;
  final int Function(List<StudentClassTerm> terms) remainingSessions;
  final void Function(int index)? onOpenTab;
  final Widget announcements;
  final Widget sessions;

  /// What the Today card offers; null while its lists are on their way. A
  /// list that failed counts as nothing to do, never as homework.
  TodayPlan? _plan() {
    if (!live.has('results') || !live.has('assigned') || !live.has('mistakes')) {
      return null;
    }
    final results = live.get<List<ExerciseResult>?>('results', null);
    final assigned = live.get<List<StudentAssignedExercise>?>('assigned', null);
    final mistakes = live.get<ExerciseMistakes?>('mistakes', null);
    return todayPlan(
      assigned: results == null || assigned == null ? const [] : assigned,
      done: ExerciseUtils.doneIds(results ?? const []),
      mistakesDue: mistakes?.dueCount(ExerciseMistakes.dayKey()) ?? 0,
    );
  }

  Widget _today(BuildContext context, TodayPlan? plan) {
    final visits = live.get<List<AttendanceRecord>?>('visits', null);
    // A class made by hand is not in this list, and the list may fail: then
    // only the room is left out.
    final timetable = live.get<List<BookableSession>>('sessions', const []);
    final next = nextBookedClass(
      visits ?? const [],
      over: {
        for (final s in timetable)
          if (s.status == 'cancelled' || s.status == 'done') s.id,
      },
    );
    return TodayCard(
      classState: !live.has('visits') || !live.has('sessions')
          ? TodayClassState.loading
          : visits == null
              ? TodayClassState.failed
              : TodayClassState.ready,
      nextClass: next,
      room: [
        for (final s in timetable)
          if (s.id == next?.sessionId) s.room,
      ].firstOrNull ?? '',
      plan: plan,
      onBookClass: () => onOpenTab?.call(1),
      onOpenClass: (s) => context.push('/student/class/${s.sessionId}'),
      onStart: (p) => context.push(switch (p.task) {
        TodayTask.mistakes => '/student/mistakes',
        TodayTask.quiz => '/student/quiz',
        _ => '/student/exercise/${p.homework!.exercise.id}',
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = _plan();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        announcements,
        _HeroHeader(
          student: student,
          live: live,
          remainingSessions: remainingSessions,
          today: _today(context, plan),
          onOpenScores: onOpenTab == null ? null : () => onOpenTab!(3),
        ),
        const SizedBox(height: 20),
        // Review 2026-12-14: homework first; it used to be below the fold.
        SectionHeader(title: l.studentHomeContinueLearning),
        _ContinueLearning(
          student: student,
          live: live,
          onTodayCard: plan?.homework?.exercise.id,
          quizOnTodayCard: plan?.task == TodayTask.quiz,
          onOpenTab: onOpenTab,
        ),
        const SizedBox(height: 20),
        sessions,
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _QuickLink(
              icon: Icons.workspace_premium_outlined,
              label: l.studentHomeQuickGrades,
              onTap: () => context.push('/student/grades'),
            ),
            _QuickLink(
              icon: Icons.folder_open_outlined,
              label: l.studentHomeQuickMaterials,
              onTap: () => context.push('/student/materials'),
            ),
            // UX review 2026-12-09: no History link here; it is a
            // bottom tab already.
          ],
        ),
      ],
    );
  }
}

/// Greeting on the left, the three tiles on the right, the Today card under
/// them; on a phone the Today card comes before the tiles.
class _HeroHeader extends StatelessWidget {
  const _HeroHeader({
    required this.student,
    required this.live,
    required this.remainingSessions,
    required this.today,
    required this.onOpenScores,
  });

  final AppUser student;
  final LiveSnapshot live;
  final int Function(List<StudentClassTerm> terms) remainingSessions;
  final Widget today;
  final VoidCallback? onOpenScores;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final greeting = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.studentHomeGreeting(student.name.split(' ').first),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          ProgressUtils.formatStudentLevelLocalized(context.l10n, student),
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );

    final tiles = _tiles(l);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: greeting),
                  const SizedBox(width: 16),
                  SizedBox(width: 440, child: tiles),
                ],
              ),
              const SizedBox(height: 14),
              today,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            greeting,
            const SizedBox(height: 12),
            today,
            const SizedBox(height: 12),
            tiles,
          ],
        );
      },
    );
  }

  Widget _tiles(AppLocalizations l) {
    // Null = the list failed: a dash, not "0 left" or "no voucher".
    final terms = live.get<List<StudentClassTerm>?>('terms', null);
    final results = live.get<List<ExerciseResult>?>('results', null);
    // Review 2026-12-14: no red "0 left, no voucher" while loading.
    final termsWaiting = live.has('terms') ? '—' : '…';
    final resultsWaiting = live.has('results') ? '—' : '…';
    final remaining = terms == null ? null : remainingSessions(terms);
    final active = [
      for (final t in terms ?? const <StudentClassTerm>[])
        if (t.isActive && t.isWithinTermDates) t,
    ];
    final primary = active.isEmpty
        ? null
        : active.reduce(
            (a, b) => a.deadlineSortKey.compareTo(b.deadlineSortKey) <= 0 ? a : b,
          );
    final deadline = DateTime.tryParse(primary?.deadlineDate ?? '');
    final stats = ExerciseUtils.resultStats(results ?? const []);
    // A round of "My mistakes" is practice too (owner 2026-12-22). Only the
    // day of the last round is known, and Quiz days are not counted here.
    final streak = ExerciseUtils.streakDays(
      results ?? const [],
      playedAt: [live.get<ExerciseMistakes?>('mistakes', null)?.lastPlayedAt],
    );
    final done = ExerciseUtils.doneIds(results ?? const []).length;
    final sessionsSubtitle = terms == null
        ? null
        : terms.isEmpty
            ? l.studentHomeNoVoucher
            : primary != null && primary.waitsForFirstClass
                ? l.voucherFromFirstClass(primary.validDays)
                : deadline == null
                    ? null
                    : l.studentHomeUntil(
                        DateFormat('d MMM', l.localeName).format(deadline),
                      );

    // UX review 2026-12-09: the three tiles share one height.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _HeroTile(
              icon: Icons.confirmation_number_outlined,
              color: remaining == null
                  ? AppColors.textSecondary
                  : remaining <= 0
                      ? AppColors.error
                      : remaining <= 2
                          ? AppColors.brandYellow
                          : AppColors.teal,
              value: remaining == null ? termsWaiting : '$remaining',
              label: l.studentHomeSessionsLeft,
              subtitle: sessionsSubtitle,
              progress: primary == null || primary.packageSize == 0
                  ? null
                  : primary.sessionsRemaining / primary.packageSize,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _HeroTile(
              icon: streak > 0
                  ? Icons.local_fire_department
                  : Icons.fitness_center_outlined,
              color: streak > 0 ? AppColors.brandYellow : AppColors.navy,
              value: results == null ? resultsWaiting : '$done',
              label: l.studentHomeExercisesDone,
              subtitle: streak > 0 ? l.studentHomeStreak(streak) : null,
              // Opens the scores (it was a card of its own further down).
              onTap: done > 0 ? onOpenScores : null,
              tooltip: done > 0 ? l.studentHomeSeeScores(done) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _HeroTile(
              icon: Icons.star_outline,
              color: AppColors.success,
              value: results == null
                  ? resultsWaiting
                  : stats.average == null
                      ? '—'
                      : '${stats.average}%',
              label: l.studentHomeAvgScore,
              subtitle:
                  stats.best == null ? null : l.studentHomeBest(stats.best!),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroTile extends StatelessWidget {
  const _HeroTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    this.subtitle,
    this.progress,
    this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String? subtitle;

  /// Fraction left on the voucher, drawn as a ring around the icon.
  final double? progress;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final card = AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 30,
                height: 30,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (progress != null)
                      CircularProgressIndicator(
                        value: progress!.clamp(0.0, 1.0),
                        strokeWidth: 3,
                        backgroundColor: color.withValues(alpha: 0.15),
                        color: color,
                      ),
                    Icon(icon, size: 16, color: color),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Shrinks instead of truncating on a narrow phone tile.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // One size for every label (wraps instead of shrinking).
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.2,
            ),
          ),
          if (subtitle != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                subtitle!,
                maxLines: 1,
                style: TextStyle(fontSize: 11, color: color),
              ),
            ),
        ],
      ),
    );
    return tooltip == null ? card : Tooltip(message: tooltip!, child: card);
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        backgroundColor: AppColors.card,
        side: BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      icon: Icon(icon, size: 18, color: AppColors.teal),
      label: Text(label),
    );
  }
}

/// The open homework that is not on the Today card, and the next lesson.
class _ContinueLearning extends StatelessWidget {
  const _ContinueLearning({
    required this.student,
    required this.live,
    required this.onTodayCard,
    required this.quizOnTodayCard,
    required this.onOpenTab,
  });

  final AppUser student;
  final LiveSnapshot live;

  /// The exercise the Today card already offers; not listed again.
  final String? onTodayCard;

  /// The Today card already has the Quiz button.
  final bool quizOnTodayCard;
  final void Function(int index)? onOpenTab;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!live.has('results') ||
        !live.has('assigned') ||
        !live.has('lessons') ||
        !live.has('progress')) {
      return const LoadingBlock(height: 72, lines: 2);
    }
    final results = live.get<List<ExerciseResult>?>('results', null);
    final given = live.get<List<StudentAssignedExercise>?>('assigned', null);
    if (results == null || given == null) {
      return AppCard(
        child: Text(
          friendlyError(null),
          style: TextStyle(color: AppColors.error),
        ),
      );
    }

    final done = ExerciseUtils.doneIds(results);
    final assigned = [...given]
      ..sort((a, b) => ExerciseUtils.compareAssigned(a, b, done: done));
    final lessons = ProgressUtils.lessonsForStudent(
      live.get<List<Lesson>>('lessons', const []),
      student,
    );
    final progressByLesson = ProgressUtils.progressByLessonId(
      live.get<List<StudentProgress>>('progress', const []),
    );
    Lesson? nextLesson;
    for (final lesson in lessons) {
      if (!(progressByLesson[lesson.id]?.completed ?? false)) {
        nextLesson = lesson;
        break;
      }
    }

    if (assigned.isEmpty && nextLesson == null) {
      return _NoHomework(
        hasLevel: (student.level ?? '').isNotEmpty,
        quizButton: !quizOnTodayCard,
      );
    }

    final pending = [
      for (final item in assigned)
        if (!done.contains(item.exercise.id)) item,
    ];
    final others = [
      for (final item in pending)
        if (item.exercise.id != onTodayCard) item,
    ];
    final counts = ExerciseUtils.homeworkCounts(assigned, done: done);
    final titleStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        // UX review 2026-12-09: the full list is the Exercises tab. On a
        // phone the Today card took the place of one of the two cards.
        final shown = others.take(constraints.maxWidth >= 600 ? 2 : 1).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Only "3 done" is already on the tile above.
            if (pending.isNotEmpty || lessons.isEmpty)
              HomeworkSummaryBar(
                pending: counts.pending,
                overdue: counts.overdue,
                done: counts.done,
              ),
            if (shown.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.studentHomeLevelPractice(
                        student.level ?? l.commonYourLevel,
                      ),
                      style: titleStyle,
                    ),
                  ),
                  if (others.length > shown.length && onOpenTab != null)
                    TextButton(
                      onPressed: () => onOpenTab!(2),
                      child: Text(l.studentHomeSeeAll(pending.length)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              AssignedExerciseGrid(
                width: constraints.maxWidth,
                items: shown,
                results: results,
                onOpen: (exercise) =>
                    context.push('/student/exercise/${exercise.id}'),
              ),
              const SizedBox(height: 8),
            ],
            if (nextLesson != null) ...[
              Text(l.studentHomeNextLesson, style: titleStyle),
              const SizedBox(height: 8),
              _NextLessonCard(lesson: nextLesson),
            ] else if (lessons.isNotEmpty && pending.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.celebration_outlined, color: AppColors.success),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l.studentHomeAllDoneSubtitle,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// No homework and no lesson: what to do instead. Only the centre can set
/// the HSK level, so a student without one gets the contact button.
class _NoHomework extends StatelessWidget {
  const _NoHomework({required this.hasLevel, required this.quizButton});

  final bool hasLevel;
  final bool quizButton;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hasLevel ? l.studentHomeNoPracticeSubtitle : l.studentHomeNoLevel,
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          if (!hasLevel) ...[
            const SizedBox(height: 10),
            ContactCentreButton(label: l.contactChat),
          ] else if (quizButton) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.push('/student/quiz'),
              icon: const Icon(Icons.videogame_asset_outlined),
              label: Text(l.todayPlayQuiz),
            ),
          ],
        ],
      ),
    );
  }
}

class _NextLessonCard extends StatelessWidget {
  const _NextLessonCard({required this.lesson});

  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      onTap: () => context.push('/student/lesson/${lesson.id}'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${lesson.order}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.studentHomeLessonMeta(lesson.termLabel, lesson.order),
                  style: TextStyle(
                    color: AppColors.teal,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  lesson.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
