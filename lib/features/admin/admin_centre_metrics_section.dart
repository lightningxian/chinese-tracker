import 'package:flutter/material.dart';
import '../progress/progress_attention_list.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/teacher_activity_utils.dart';
import '../../core/utils/teacher_attention_utils.dart';
import '../../core/utils/teacher_stats_utils.dart';
import '../../core/widgets/cohort_stats_widgets.dart';
import '../../core/widgets/live_values.dart';
import '../../core/widgets/teacher_activity_widgets.dart';
import '../../models/app_user.dart';
import '../../models/class_session.dart';
import '../../models/exercise.dart';
import '../../models/exercise_assignment.dart';
import '../../models/exercise_result.dart';
import '../../models/student_class_term.dart';
import '../../models/student_progress.dart';
import '../../models/teacher_dashboard_stat_kind.dart';
import '../../models/admin_dashboard_stat_kind.dart';
import '../../services/firestore_service.dart';

class AdminCentreMetricsSection extends StatelessWidget {
  const AdminCentreMetricsSection({
    super.key,
    required this.onCentreStatTap,
  });

  final ValueChanged<TeacherDashboardStatKind> onCentreStatTap;

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();
    // Per-teacher content model: centre metrics do not depend on
    // CONTENT_OWNER_ID. Lesson/progress detail screens aggregate via
    // AppConstants.contentOwnerFor(student).

    // Review 2026-12-09: one LiveValues (all lists opened once, together;
    // nested StreamBuilders reopened the inner ones on every change) over
    // recent history (FirestoreService.dashboardDays).
    return LiveValues(
      streams: {
        'students': () => firestore.watchAllStudents(),
        'teachers': () => firestore.watchAllTeachers(),
        'progress': () => firestore.watchAllStudentProgress(),
        'assignments': () => firestore.watchRecentExerciseAssignments(),
        'results': () => firestore.watchRecentExerciseResults(),
        'terms': () => firestore.watchAllClassTerms(),
        'exercises': () => firestore.watchAllExercises(),
        'sessions': () => firestore.watchRecentClassSessions(),
      },
      builder: (context, live) {
        final students = live.get<List<AppUser>>('students', const []);
        final progress = live.get<List<StudentProgress>>('progress', const []);
        final assignments =
            live.get<List<ExerciseAssignment>>('assignments', const []);
        final results = live.get<List<ExerciseResult>>('results', const []);
        final classTerms = live.get<List<StudentClassTerm>>('terms', const []);
        final exercises = live.get<List<Exercise>>('exercises', const []);
        final sessions = live.get<List<ClassSession>>('sessions', const []);
        final teachers = live.get<List<AppUser>>('teachers', const []);

        final exercisesById = {
          for (final e in exercises) e.id: e,
        };

        final homeworkOverview =
            TeacherActivityUtils.buildHomeworkOverview(
          students: students,
          assignments: assignments,
          results: results,
          exercisesById: exercisesById,
        );

        final attentionItems =
            TeacherAttentionUtils.buildItems(
          students: students,
          progress: progress,
          assignments: assignments,
          exerciseResults: results,
          classTerms: classTerms,
          includeActivity: false,
        );

        final cohortStats =
            TeacherStatsUtils.buildCohortStats(
          students: students,
          progress: progress,
          assignments: assignments,
          results: results,
          classTerms: classTerms,
          sessions: sessions,
          homeworkOverview: homeworkOverview,
          attentionItems: attentionItems,
        );

        final weeklyActivity =
            TeacherActivityUtils.buildWeeklyActivity(
          progress: progress,
          results: results,
        );

        return Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            WeeklyActivityChart(
              days: weeklyActivity,
              onTap: () => onCentreStatTap(
                TeacherDashboardStatKind.weeklyActivity,
              ),
            ),
            const SizedBox(height: 20),
            CohortStatsGrid(
              stats: cohortStats,
              onStatTap: onCentreStatTap,
            ),
            const SizedBox(height: 20),
            HomeworkOverviewCard(
              overview: homeworkOverview,
              onTap: () => onCentreStatTap(
                TeacherDashboardStatKind
                    .homeworkOverview,
              ),
            ),
            const SizedBox(height: 20),
            // Build 4: students needing attention,
            // filtered by level and teacher.
            ProgressAttentionList(teachers: teachers, maxRows: 10),
          ],
        );
      },
    );
  }
}

void openAdminCentreStatDetail(
  BuildContext context,
  TeacherDashboardStatKind kind,
) {
  context.push('/admin/dashboard/stat/${kind.routeSlug}');
}

void openAdminPlatformStatDetail(
  BuildContext context,
  AdminDashboardStatKind kind,
) {
  context.push('/admin/dashboard/stat/${kind.routeSlug}');
}
