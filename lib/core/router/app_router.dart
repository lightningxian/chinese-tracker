import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/auth/first_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/test_login_screen.dart';
import '../../features/auth/complete_profile_screen.dart';
import '../../features/auth/waiting_approval_screen.dart';
import '../../features/legal/privacy_policy_page.dart';
import '../../models/placement.dart';
import '../../models/admin_dashboard_stat_kind.dart';
import '../../models/class_session.dart';
import '../../models/app_user.dart';
import '../../l10n/l10n.dart';
import '../widgets/shell_nested_page.dart';
import '../../models/dashboard_stat_routes.dart';
import '../../models/exercise.dart';
import '../../models/teacher_dashboard_stat_kind.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import 'deferred_page.dart';
import 'leave_guard.dart';
import 'route_guard.dart';
import 'pages/common.dart' deferred as common;
import 'pages/landing.dart' deferred as landing;
import 'pages/parent.dart' deferred as parent;
import 'pages/placement.dart' deferred as placement;
import 'pages/staff.dart' deferred as staff;
import 'pages/student.dart' deferred as student;
import 'pages/tests.dart' deferred as tests;

class AppRouter {
  /// [startAt] = the first page (after a preview opened or closed); null =
  /// the address bar decides. [preview]: an admin looks at the app as
  /// someone else (owner 2026-12-22).
  static GoRouter create(
    AuthService auth, {
    String? startAt,
    bool preview = false,
  }) {
    // Start downloading the signed-in person's own pages at once, so they
    // are usually in before the first page asks for them.
    void preload() {
      final user = auth.appUser;
      if (user == null) return;
      final home = switch (user.role) {
        AppConstants.roleAdmin => '/admin',
        AppConstants.roleTeacher => '/teacher',
        AppConstants.roleParent => '/parent',
        _ => '/student',
      };
      DeferredLibraries.load(_libsFor(home)).catchError((Object _) {});
    }

    auth.addListener(preload);
    preload();

    // Review 2026-12-14: a page opened over another shows in the address
    // too, so the browser's Back leaves that page (not the app) and
    // Refresh reopens it.
    GoRouter.optionURLReflectsImperativeAPIs = true;

    return GoRouter(
      initialLocation: startAt ?? '/',
      overridePlatformDefaultLocation: startAt != null,
      refreshListenable: auth,
      // A preview leaves no entries of its own in the browser history: Back
      // met them later in the admin's app and bounced off (2026-12-22).
      routerNeglect: preview,
      // Review 2026-12-09: the rules live in route_guard.dart (tested).
      // Owner 2026-12-16: a running test part stays on screen (Back).
      redirect: (context, state) => LeaveGuard.redirect(state.uri) ?? routeGuard(
        location: state.matchedLocation,
        fullUri: state.uri.toString(),
        fromParam: state.uri.queryParameters['from'],
        initializing: auth.isInitializing,
        signedIn: auth.isSignedIn,
        user: auth.appUser,
        profileLoading: auth.isProfileLoading,
        mustChangePassword: auth.mustChangePassword,
        preview: preview,
        debugMode: kDebugMode,
      ),
      routes: deferAll([
        GoRoute(
          path: '/',
          builder: (_, __) => landing.LandingScreen(),
        ),
        // The front page in Indonesian (web/index.html); in the app the
        // language switch does this.
        GoRoute(path: '/id', redirect: (_, __) => '/'),
        GoRoute(
          path: '/splash',
          builder: (_, __) => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (_, __) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (_, state) => RegisterScreen(
            initialResultCode: state.uri.queryParameters['placement'],
          ),
        ),
        GoRoute(
          path: '/waiting',
          builder: (_, __) => const WaitingApprovalScreen(),
        ),
        GoRoute(
          path: '/change-password',
          builder: (_, __) => const FirstPasswordScreen(),
        ),
        GoRoute(
          path: '/privacy',
          builder: (_, __) => const PrivacyPolicyPage(),
        ),
        // Build 3: the public placement test (no account).
        GoRoute(
          path: '/placement',
          builder: (_, state) => placement.PlacementHomePage(
            initialToken: state.uri.queryParameters['token'],
          ),
        ),
        GoRoute(
          path: '/placement/test',
          onExit: LeaveGuard.onExit,
          builder: (_, state) => placement.placementTestPage(state.extra),
        ),
        GoRoute(
          path: '/placement/result',
          builder: (_, state) => placement.PlacementResultPage(
            result: state.extra is VisitorResult
                ? state.extra! as VisitorResult
                : null,
          ),
        ),
        if (kDebugMode)
          GoRoute(
            path: '/dev-login',
            builder: (_, __) => const TestLoginScreen(),
          ),
        GoRoute(
          path: '/complete-profile',
          builder: (_, __) => const CompleteProfileScreen(),
        ),
        ShellRoute(
          builder: (context, state, child) => staff.AdminShell(child: child),
          routes: [
            GoRoute(
              path: '/admin',
              builder: (_, __) => const SizedBox.shrink(),
              routes: [
                GoRoute(
                  path: 'dashboard/stat/:kind',
                  builder: (_, state) {
                    final slug = state.pathParameters['kind']!;
                    final adminKind =
                        AdminDashboardStatKind.fromRouteSlug(slug);
                    if (adminKind != null) {
                      return staff.AdminDashboardStatDetailScreen(
                        kind: adminKind,
                        embedded: true,
                      );
                    }
                    final centreKind =
                        TeacherDashboardStatKind.fromRouteSlug(slug);
                    if (centreKind != null) {
                      return staff.TeacherDashboardStatDetailScreen(
                        kind: centreKind,
                        embedded: true,
                        routes: DashboardStatRoutes.admin,
                      );
                    }
                    return const Scaffold(
                      body: Center(child: Text('Unknown dashboard stat')),
                    );
                  },
                ),
                GoRoute(
                  path: 'users/new',
                  builder: (_, __) =>
                      staff.AdminCreateUserScreen(embedded: true),
                ),
                GoRoute(
                  path: 'classes-now',
                  builder: (_, __) => staff.AdminLiveClassesPage(embedded: true),
                ),
                GoRoute(
                  path: 'quiz-words',
                  builder: (_, __) => staff.QuizEditorPage(embedded: true),
                ),
                GoRoute(
                  path: 'preview',
                  builder: (_, __) => staff.PreviewPage(embedded: true),
                ),
                GoRoute(
                  path: 'timetable',
                  builder: (_, state) => staff.AdminTimetableScreen(
                    embedded: true,
                    initialView:
                        state.uri.queryParameters['view'] == 'followup' ? 3 : 0,
                  ),
                ),
                GoRoute(
                  path: 'attention',
                  builder: (context, _) => ShellNestedPage(
                    embedded: true,
                    title: context.l10n.dutyAttention,
                    child: StreamBuilder<List<AppUser>>(
                      stream: context.read<FirestoreService>().watchAllTeachers(),
                      builder: (context, t) => ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          staff.ProgressAttentionList(teachers: t.data ?? const []),
                        ],
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'users/approval',
                  builder: (_, __) =>
                      staff.RegistrationApprovalPage(embedded: true),
                ),
                GoRoute(
                  path: 'users/:id/edit',
                  builder: (_, state) => staff.AdminEditUserScreen(
                    userId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                // One page per student: profile, vouchers, payments,
                // attendance, evaluations, practice results, progress.
                GoRoute(
                  path: 'users/:id/progress',
                  builder: (_, state) => common.StudentProgressReportScreen(
                    studentId: state.pathParameters['id']!,
                    embedded: true,
                    page: true,
                  ),
                ),
                GoRoute(
                  path: 'users/:id',
                  builder: (_, state) => staff.UserProfileRoute(
                    userId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                // Owner 2026-12-16: the paper term list, filled by the app.
                GoRoute(
                  path: 'vouchers/sheet',
                  builder: (_, __) => staff.TermSheetPage(embedded: true),
                ),
                GoRoute(
                  path: 'vouchers/new',
                  builder: (_, __) =>
                      staff.AdminVoucherFormScreen(embedded: true),
                ),
                // Owner 2026-12-11: one voucher as a class history.
                GoRoute(
                  path: 'vouchers/:id',
                  builder: (_, state) => staff.VoucherDetailPage(
                    termId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'vouchers/:id/edit',
                  builder: (_, state) => staff.AdminVoucherFormScreen(
                    termId: state.pathParameters['id'],
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'exercise/new',
                  builder: (context, state) {
                    final user = auth.appUser!;
                    final extra = state.extra;
                    // New exercises are packages built from the bank. A
                    // worksheet just scanned arrives as its sheet codes.
                    return staff.ExercisePackageFormScreen(
                      teacherId: AppConstants.contentTeacherId(user),
                      embedded: true,
                      initialSheets:
                          extra is List<String> ? extra : const <String>[],
                    );
                  },
                ),
                GoRoute(
                  path: 'exercise/:id/edit',
                  builder: (context, state) {
                    final user = auth.appUser!;
                    final exercise = state.extra as Exercise?;
                    if (exercise != null && exercise.isPackage) {
                      return staff.ExercisePackageFormScreen(
                        teacherId: AppConstants.contentTeacherId(user),
                        exercise: exercise,
                        embedded: true,
                      );
                    }
                    // Older exercises keep their questions inside the
                    // document and the original editor.
                    return staff.TeacherExerciseFormScreen(
                      teacherId: AppConstants.contentTeacherId(user),
                      exercise: exercise,
                      embedded: true,
                    );
                  },
                ),
                // Owner 2026-12-22: who did an exercise and how it went.
                GoRoute(
                  path: 'exercise/:id/results',
                  builder: (_, state) => staff.ExerciseResultsPage(
                    exerciseId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'exercise-result/:id',
                  builder: (_, state) => common.ExerciseReviewPage(
                    resultId: state.pathParameters['id']!,
                    staff: true,
                  ),
                ),
                GoRoute(
                  path: 'session/new',
                  builder: (context, state) {
                    final user = auth.appUser!;
                    return staff.TeacherSessionFormScreen(
                      teacherId: user.uid,
                      isAdmin: true,
                      initialDate: DateTime.tryParse(
                        state.uri.queryParameters['date'] ?? '',
                      ),
                      embedded: true,
                    );
                  },
                ),
                GoRoute(
                  path: 'session/:id/edit',
                  builder: (context, state) => staff.ClassEditPage(
                    sessionId: state.pathParameters['id']!,
                    ownUid: auth.appUser!.uid,
                    isAdmin: true,
                    session: state.extra as ClassSession?,
                  ),
                ),
                GoRoute(
                  path: 'session/:id',
                  builder: (context, state) => staff.ClassDetailPage(
                    sessionId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'question-bank',
                  builder: (_, __) => staff.QuestionBankScreen(embedded: true),
                  routes: [
                    GoRoute(
                      path: ':sheet/explanations',
                      builder: (_, state) => staff.ExplanationsPage(
                        sheetKey: state.pathParameters['sheet']!,
                        embedded: true,
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'levels',
                  builder: (_, __) =>
                      staff.ExerciseLevelsScreen(embedded: true),
                  routes: [
                    GoRoute(
                      path: 'new',
                      builder: (_, __) =>
                          staff.ExerciseLevelEditorScreen(embedded: true),
                    ),
                    GoRoute(
                      path: ':id/edit',
                      builder: (_, state) => staff.ExerciseLevelEditorScreen(
                        embedded: true,
                        levelId: state.pathParameters['id'],
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'settings',
                  builder: (_, __) => staff.OrgSettingsScreen(embedded: true),
                ),
                GoRoute(
                  path: 'price-list',
                  builder: (_, __) =>
                      staff.AdminPriceListScreen(embedded: true),
                ),
                GoRoute(
                  path: 'audit-logs',
                  builder: (_, __) => staff.AuditLogsScreen(embedded: true),
                ),
                GoRoute(
                  path: 'app-errors',
                  builder: (_, __) => staff.ClientErrorsScreen(embedded: true),
                ),
                // Supervised tests (Build 1).
                GoRoute(
                  path: 'tests/formats',
                  builder: (_, __) =>
                      tests.TestFormatsScreen(embedded: true),
                ),
                GoRoute(
                  path: 'tests/codes',
                  builder: (_, __) => tests.TestCodesScreen(embedded: true),
                ),
                GoRoute(
                  path: 'tests/codes/new',
                  builder: (_, state) => tests.TestCodeFormScreen(
                    initialSheet: state.uri.queryParameters['sheet'],
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/codes/:id/edit',
                  builder: (_, state) => tests.TestCodeFormScreen(
                    editId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/supervise/:id',
                  builder: (_, state) => tests.TestSupervisionScreen(
                    sessionId: state.pathParameters['id']!,
                    basePath: '/admin/tests',
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/marking',
                  builder: (context, _) =>
                      tests.MarkingScreen(user: auth.appUser!, embedded: true),
                ),
                // Build 2B: promotion recommendations and leaderboards.
                GoRoute(
                  path: 'tests/promotion',
                  builder: (_, __) => tests.PromotionScreen(embedded: true),
                ),
                GoRoute(
                  path: 'tests/leaderboard/:codeId',
                  builder: (_, state) => tests.LeaderboardScreen(
                    codeId: state.pathParameters['codeId']!,
                    staff: true,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/results',
                  builder: (_, state) => tests.TestResultsScreen(
                    basePath: '/admin/tests',
                    codeId: state.uri.queryParameters['code'],
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/result/:id',
                  builder: (_, state) => tests.TestResultScreen(
                    resultId: state.pathParameters['id']!,
                    staff: true,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'materials',
                  builder: (context, _) {
                    final user = auth.appUser!;
                    return common.MaterialsScreen(
                      ownerId: AppConstants.contentOwnerFor(user),
                      embedded: true,
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        ShellRoute(
          builder: (context, state, child) => staff.TeacherShell(child: child),
          routes: [
            GoRoute(
              path: '/teacher',
              builder: (_, __) => const SizedBox.shrink(),
              routes: [
                GoRoute(
                  path: 'student/:id/progress',
                  builder: (_, state) => common.StudentProgressReportScreen(
                    studentId: state.pathParameters['id']!,
                    embedded: true,
                    page: true,
                  ),
                ),
                GoRoute(
                  path: 'student/:id',
                  builder: (_, state) => staff.StudentDetailScreen(
                    studentId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'dashboard/stat/:kind',
                  builder: (_, state) {
                    final kind = TeacherDashboardStatKind.fromRouteSlug(
                      state.pathParameters['kind']!,
                    );
                    if (kind == null) {
                      return const Scaffold(
                        body: Center(child: Text('Unknown dashboard stat')),
                      );
                    }
                    return staff.TeacherDashboardStatDetailScreen(
                      kind: kind,
                      embedded: true,
                    );
                  },
                ),
                GoRoute(
                  path: 'exercise/new',
                  builder: (context, _) => staff.ExercisePackageFormScreen(
                    teacherId: auth.appUser!.uid,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'exercise/:id/edit',
                  builder: (context, state) {
                    final exercise = state.extra as Exercise?;
                    if (exercise != null && exercise.isPackage) {
                      return staff.ExercisePackageFormScreen(
                        teacherId: auth.appUser!.uid,
                        exercise: exercise,
                        embedded: true,
                      );
                    }
                    return staff.TeacherExerciseFormScreen(
                      teacherId: auth.appUser!.uid,
                      exercise: exercise,
                      embedded: true,
                    );
                  },
                ),
                // Owner 2026-12-22: who did an exercise and how it went.
                GoRoute(
                  path: 'exercise/:id/results',
                  builder: (_, state) => staff.ExerciseResultsPage(
                    exerciseId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'exercise-result/:id',
                  builder: (_, state) => common.ExerciseReviewPage(
                    resultId: state.pathParameters['id']!,
                    staff: true,
                  ),
                ),
                GoRoute(
                  path: 'session/new',
                  builder: (context, state) => staff.TeacherSessionFormScreen(
                    teacherId: auth.appUser!.uid,
                    initialDate: DateTime.tryParse(
                      state.uri.queryParameters['date'] ?? '',
                    ),
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'session/:id/edit',
                  builder: (context, state) => staff.ClassEditPage(
                    sessionId: state.pathParameters['id']!,
                    ownUid: auth.appUser!.uid,
                    session: state.extra as ClassSession?,
                  ),
                ),
                GoRoute(
                  path: 'session/:id',
                  builder: (context, state) => staff.ClassDetailPage(
                    sessionId: state.pathParameters['id']!,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'schedule',
                  builder: (_, __) => staff.TeacherScheduleScreen(),
                ),
                GoRoute(
                  path: 'calendar',
                  builder: (context, _) {
                    final user = auth.appUser!;
                    final firestore = context.read<FirestoreService>();
                    return common.ClassCalendarScreen(
                      title: 'Calendar',
                      showAppBar: false,
                      sessions: firestore.watchMyTeachingSessions(user.uid),
                      onTapSession: (s) =>
                          context.push('/teacher/session/${s.id}'),
                    );
                  },
                ),
                GoRoute(
                  path: 'grades',
                  builder: (_, __) => staff.TeacherGradesTab(),
                ),
                GoRoute(
                  path: 'question-bank',
                  builder: (_, __) => staff.QuestionBankScreen(embedded: true),
                  routes: [
                    GoRoute(
                      path: ':sheet/explanations',
                      builder: (_, state) => staff.ExplanationsPage(
                        sheetKey: state.pathParameters['sheet']!,
                        embedded: true,
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'levels',
                  builder: (_, __) =>
                      staff.ExerciseLevelsScreen(embedded: true),
                  routes: [
                    GoRoute(
                      path: 'new',
                      builder: (_, __) =>
                          staff.ExerciseLevelEditorScreen(embedded: true),
                    ),
                    GoRoute(
                      path: ':id/edit',
                      builder: (_, state) => staff.ExerciseLevelEditorScreen(
                        embedded: true,
                        levelId: state.pathParameters['id'],
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'materials',
                  builder: (context, _) {
                    final user = auth.appUser!;
                    return common.MaterialsScreen(
                      ownerId: AppConstants.contentOwnerFor(user),
                      embedded: true,
                    );
                  },
                ),
                // Supervised tests (Build 1).
                GoRoute(
                  path: 'tests/supervise/:id',
                  builder: (_, state) => tests.TestSupervisionScreen(
                    sessionId: state.pathParameters['id']!,
                    basePath: '/teacher/tests',
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/marking',
                  builder: (context, _) =>
                      tests.MarkingScreen(user: auth.appUser!, embedded: true),
                ),
                GoRoute(
                  path: 'tests/leaderboard/:codeId',
                  builder: (_, state) => tests.LeaderboardScreen(
                    codeId: state.pathParameters['codeId']!,
                    staff: true,
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/results',
                  builder: (_, state) => tests.TestResultsScreen(
                    basePath: '/teacher/tests',
                    codeId: state.uri.queryParameters['code'],
                    embedded: true,
                  ),
                ),
                GoRoute(
                  path: 'tests/result/:id',
                  builder: (_, state) => tests.TestResultScreen(
                    resultId: state.pathParameters['id']!,
                    staff: true,
                    embedded: true,
                  ),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/student',
          builder: (_, __) => student.StudentShell(),
          routes: [
            GoRoute(
              path: 'class/:sessionId',
              builder: (context, state) => student.StudentClassDetailScreen(
                sessionId: state.pathParameters['sessionId']!,
                student: auth.appUser!,
              ),
            ),
            GoRoute(
              path: 'exercise/:id',
              builder: (_, state) => student.ExerciseScreen(
                exerciseId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: 'exercise-result/:id',
              builder: (_, state) => common.ExerciseReviewPage(
                resultId: state.pathParameters['id']!,
              ),
            ),
            // The wrong questions again: the day's list, or one result's.
            GoRoute(
              path: 'mistakes',
              builder: (_, state) => student.MistakesScreen(
                resultId: state.uri.queryParameters['result'],
              ),
            ),
            // Quiz (owner 2026-12-16): the HSK paths, a path's level map, a level.
            GoRoute(
              path: 'quiz',
              builder: (_, __) => student.QuizHomeScreen(),
              routes: [
                GoRoute(
                  path: ':hsk',
                  builder: (_, state) => student.QuizPathScreen(
                    hsk: int.tryParse(state.pathParameters['hsk']!) ?? 1,
                  ),
                  routes: [
                    // Before `:level`, which would take it as a level.
                    GoRoute(
                      path: 'words',
                      builder: (_, state) => student.QuizWordsScreen(
                        hsk: int.tryParse(state.pathParameters['hsk']!) ?? 1,
                      ),
                    ),
                    GoRoute(
                      path: ':level',
                      // `mistakes` = practise the missed words (level 0).
                      builder: (_, state) => student.QuizPlayScreen(
                        hsk: int.tryParse(state.pathParameters['hsk']!) ?? 1,
                        levelNo: state.pathParameters['level'] == 'mistakes'
                            ? 0
                            : (int.tryParse(state.pathParameters['level']!) ?? 1).clamp(1, 1000),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            // Supervised tests (Build 1).
            GoRoute(
              path: 'test',
              onExit: LeaveGuard.onExit,
              builder: (_, state) => tests.TestPlayerScreen(
                token: state.uri.queryParameters['token'],
                codeId: state.uri.queryParameters['code'],
              ),
            ),
            GoRoute(
              path: 'test-result/:id',
              builder: (_, state) => tests.TestResultScreen(
                resultId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: 'test-leaderboard/:codeId',
              builder: (_, state) => tests.LeaderboardScreen(
                codeId: state.pathParameters['codeId']!,
              ),
            ),
            GoRoute(
              path: 'test-review/:codeId',
              builder: (_, state) => tests.TestReviewScreen(
                codeId: state.pathParameters['codeId']!,
                resultId: state.uri.queryParameters['result'],
              ),
            ),
            GoRoute(
              path: 'lesson/:id',
              builder: (_, state) => student.LessonDetailScreen(
                lessonId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: 'calendar',
              builder: (context, _) {
                final user = auth.appUser!;
                final firestore = context.read<FirestoreService>();
                final ownerId = AppConstants.contentOwnerFor(user);
                return common.ClassCalendarScreen(
                  title: 'Calendar',
                  sessions: firestore.watchTeacherSessions(ownerId),
                  onTapSession: (s) => context.push('/student/class/${s.id}'),
                );
              },
            ),
            GoRoute(
              path: 'grades',
              builder: (_, __) => Scaffold(
                backgroundColor: AppColors.surface,
                appBar: AppBar(
                  backgroundColor: AppColors.card,
                  foregroundColor: AppColors.navy,
                  elevation: 0,
                  title: const Text(
                    'Grades',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                body: common.TranscriptView(studentId: auth.appUser!.uid),
              ),
            ),
            GoRoute(
              path: 'materials',
              builder: (context, _) {
                final user = auth.appUser!;
                return common.MaterialsScreen(
                  ownerId: AppConstants.contentOwnerFor(user),
                  readOnly: true,
                );
              },
            ),
          ],
        ),
        GoRoute(
          path: '/parent',
          builder: (_, __) => parent.ParentShell(),
          routes: [
            // The server lets a linked parent only.
            GoRoute(
              path: 'exercise-result/:id',
              builder: (_, state) => common.ExerciseReviewPage(
                resultId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: 'calendar/:childId',
              builder: (context, state) {
                final firestore = context.read<FirestoreService>();
                final parent = auth.appUser!;
                final childId = state.pathParameters['childId'];
                // A parent may only open a calendar for a linked child.
                if (childId == null || !parent.studentIds.contains(childId)) {
                  return common.ClassCalendarScreen(
                    title: 'Calendar',
                    sessions: Stream.value(const []),
                  );
                }
                return common.ClassCalendarScreen(
                  title: 'Calendar',
                  sessions: _parentChildSessions(context, firestore, childId),
                );
              },
            ),
            GoRoute(
              path: 'grades/:childId',
              builder: (context, state) {
                final parent = auth.appUser!;
                final childId = state.pathParameters['childId'];
                // A parent may only open a transcript for a linked child.
                if (childId == null || !parent.studentIds.contains(childId)) {
                  return const Scaffold(
                    body: Center(child: Text('Not available.')),
                  );
                }
                return Scaffold(
                  backgroundColor: AppColors.surface,
                  appBar: AppBar(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.navy,
                    elevation: 0,
                    title: const Text(
                      'Grades',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  body: common.TranscriptView(studentId: childId),
                );
              },
            ),
            GoRoute(
              path: 'materials/:childId',
              builder: (context, state) {
                final firestore = context.read<FirestoreService>();
                final parent = auth.appUser!;
                final childId = state.pathParameters['childId'];
                if (childId == null || !parent.studentIds.contains(childId)) {
                  return const Scaffold(
                    body: Center(child: Text('Not available.')),
                  );
                }
                return FutureBuilder(
                  future: firestore.getUser(childId),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final child = snap.data;
                    if (child == null) {
                      return const Scaffold(
                        body: Center(child: Text('Not available.')),
                      );
                    }
                    return common.MaterialsScreen(
                      ownerId: AppConstants.contentOwnerFor(child),
                      readOnly: true,
                    );
                  },
                );
              },
            ),
          ],
        ),
      ], ''),
    );
  }

  /// The page groups an address needs (Build 10: each is its own download
  /// on the web; the sign-in, sign-up and waiting pages are in the first).
  static Map<String, Future<void> Function()> _libsFor(String path) {
    bool under(String root) => path == root || path.startsWith('$root/');
    if (path == '/') return {'landing': () => landing.loadLibrary()};
    if (under('/placement')) {
      return {'placement': () => placement.loadLibrary()};
    }
    if (under('/admin') || under('/teacher')) {
      return {
        'staff': () => staff.loadLibrary(),
        'tests': () => tests.loadLibrary(),
        'common': () => common.loadLibrary(),
      };
    }
    if (under('/student')) {
      return {
        'student': () => student.loadLibrary(),
        'tests': () => tests.loadLibrary(),
        'common': () => common.loadLibrary(),
      };
    }
    if (under('/parent')) {
      return {
        'parent': () => parent.loadLibrary(),
        'common': () => common.loadLibrary(),
      };
    }
    return const {};
  }

  /// Wraps every page builder so its groups are loaded before it runs. A
  /// field a route uses must be copied here, or it is lost (`onExit` was
  /// until 2026-12-22, so a pop could leave a running test).
  @visibleForTesting
  static List<RouteBase> deferAll(List<RouteBase> routes, String parent) => [
        for (final r in routes)
          if (r is GoRoute && r.builder == null)
            r // only sends people on (/id)
          else if (r is GoRoute)
            () {
              final full = r.path.startsWith('/')
                  ? r.path
                  : parent == '/'
                      ? '/${r.path}'
                      : '$parent/${r.path}';
              final libs = _libsFor(full);
              final builder = r.builder!;
              return GoRoute(
                path: r.path,
                onExit: r.onExit,
                builder: libs.isEmpty
                    ? builder
                    : (context, state) => DeferredPage(
                          libs: libs,
                          builder: (context) => builder(context, state),
                        ),
                routes: deferAll(r.routes, full),
              );
            }()
          else if (r is ShellRoute)
            () {
              final first = r.routes.whereType<GoRoute>().first.path;
              final libs = _libsFor(first);
              final builder = r.builder!;
              return ShellRoute(
                builder: (context, state, child) => DeferredPage(
                  libs: libs,
                  builder: (context) => builder(context, state, child),
                ),
                routes: deferAll(r.routes, parent),
              );
            }()
          else
            r,
      ];

  static Stream<List<ClassSession>> _parentChildSessions(
    BuildContext context,
    FirestoreService firestore,
    String? childId,
  ) {
    if (childId == null || childId.isEmpty) return Stream.value(const []);
    // Owner 2026-12-15 (no fixed teacher per student): the calendar shows the
    // classes the child is booked in.
    return firestore.watchStudentBookedSessions(childId);
  }
}
