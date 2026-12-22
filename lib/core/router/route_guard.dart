import '../../models/app_user.dart';
import '../constants/exercise_authoring_platform.dart';

/// Where the app sends someone before showing [location] (review 2026-12-09:
/// pulled out of `app_router.dart` so the rules can be tested). Returns
/// null to show the page, or the path to go to instead.
///
/// The order matters: still loading → splash; signed out → front page;
/// no profile → complete profile; must change password → that page (even
/// before the waiting page); pending → waiting page; then each role stays in
/// its own section.
String? routeGuard({
  required String location,
  required String fullUri,
  String? fromParam,
  required bool initializing,
  required bool signedIn,
  required AppUser? user,
  required bool profileLoading,
  required bool mustChangePassword,
  bool preview = false,
  bool debugMode = false,
}) {
  // Hold on the splash while the profile loads, remembering where the user
  // was headed so deep links and browser refreshes land there.
  if (initializing) {
    if (location == '/splash') return null;
    return Uri(path: '/splash', queryParameters: {'from': fullUri}).toString();
  }
  if (location == '/splash') {
    final from = fromParam;
    final safe = from != null &&
        from.startsWith('/') &&
        !from.startsWith('//') &&
        !from.startsWith('/splash');
    return safe ? from : '/';
  }

  final hasProfile = user != null;
  final onPublic = location == '/' ||
      location == '/login' ||
      location == '/register' ||
      location == '/splash' ||
      (debugMode && location == '/dev-login');
  final onComplete = location == '/complete-profile';
  // Build 3: the public placement test works signed in or not.
  // Not in a preview (owner 2026-12-22): its functions answer anyone, so a
  // test sat there would be a real one.
  final onPlacement =
      location == '/placement' || location.startsWith('/placement/');
  if (onPlacement && !preview) return null;
  // Owner 2026-11-24: the privacy policy is public (App Store).
  if (location == '/privacy') return null;
  final onWaiting = location == '/waiting';
  final onChangePassword = location == '/change-password';

  if (!signedIn && !onPublic) return '/';
  if (signedIn && !hasProfile && !onComplete) {
    // Mid sign-in the auth user exists before the profile is loaded; wait
    // for AuthService to notify instead of redirecting.
    return profileLoading ? null : '/complete-profile';
  }

  if (signedIn && hasProfile) {
    // Owner 2026-12-04: still on the starting password → choose one before
    // anything else (also before the waiting page).
    if (mustChangePassword) {
      return onChangePassword ? null : '/change-password';
    }
    // Build 3: a pending or rejected student sees only the waiting page
    // (the rules refuse everything else too).
    if (user.awaitsApproval) return onWaiting ? null : '/waiting';
    final home = user.isAdmin
        ? '/admin'
        : user.isTeacher
            ? '/teacher'
            : user.isParent
                ? '/parent'
                : '/student';
    // Keep each role within its own section.
    final inOtherSection = (location.startsWith('/admin') ||
            location.startsWith('/teacher') ||
            location.startsWith('/student') ||
            location.startsWith('/parent')) &&
        !location.startsWith(home);
    if (inOtherSection) return home;

    if (onPublic ||
        onPlacement ||
        onComplete ||
        onWaiting ||
        onChangePassword) {
      return home;
    }

    final authoringRedirect =
        ExerciseAuthoringPlatform.redirectFromAuthoringRoute(location, user);
    if (authoringRedirect != null) return authoringRedirect;
  }
  return null;
}
