import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../firebase_options_staging.dart';
import '../../l10n/two_language_delegates.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/locale_controller.dart';
import '../../services/materials_storage_service.dart';
import '../../services/notification_service.dart';
import '../../services/payment_service.dart';
import '../../services/push_service.dart';
import '../../services/question_bank_media_service.dart';
import '../../services/theme_controller.dart';
import '../constants/app_constants.dart';
import '../constants/build_flags.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';
import '../update/app_update_bar.dart';
import '../utils/load_errors.dart';
import 'preview_bar.dart';
import 'preview_controller.dart';
import 'preview_session.dart';

/// Shows one session tree at a time (owner 2026-12-22): the admin's own app,
/// or the preview of a student, a teacher or a parent. While the two change places
/// there is only a loading page, so the old tree is gone before the new one
/// asks for its Firebase.
class SessionHost extends StatelessWidget {
  const SessionHost({super.key, required this.controller, this.builder = _app});

  final PreviewController controller;

  /// Tests give their own tree.
  final Widget Function(PreviewController controller) builder;

  static Widget _app(PreviewController c) => AppSession(
        previewUser: c.user,
        startAt: c.startAt,
        knownUser: c.adminUser,
        keepUser: (user) => c.adminUser = user,
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => controller.switching
            ? Directionality(
                textDirection: TextDirection.ltr,
                child: ColoredBox(
                  color: AppColors.surface,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
              )
            : KeyedSubtree(
                key: ValueKey(controller.sessionNo),
                child: builder(controller),
              ),
      );
}

/// Everything that belongs to one sign-in: its services, its router and its
/// pages. The services take their Firebase from `ActiveFirebase` here, once.
class AppSession extends StatefulWidget {
  const AppSession({
    super.key,
    this.previewUser,
    this.startAt,
    this.knownUser,
    this.keepUser,
    this.auth,
  });

  /// Whom the preview shows; null = the app's own sign-in.
  final AppUser? previewUser;

  /// The first page; null = the address bar decides.
  final String? startAt;

  /// The app's own sign-in: its profile from before a preview, and where to
  /// leave it when one opens.
  final AppUser? knownUser;
  final ValueChanged<AppUser?>? keepUser;

  /// For tests.
  final FirebaseAuth? auth;

  @override
  State<AppSession> createState() => _AppSessionState();
}

class _AppSessionState extends State<AppSession> {
  late final PreviewSession _preview;
  late final PushService _push;
  late final ThemeController _theme;
  late final AuthService _authService;
  // Build 10: the report, scan and answer-sheet services are created by
  // the staff screens that use them, so their PDF and image libraries are
  // not part of the first download on the web.
  late final FirestoreService _firestoreService;
  late final NotificationService _notificationService;
  late final PaymentService _paymentService;
  late final MaterialsStorageService _materialsStorageService;
  late final QuestionBankMediaService _questionBankMediaService;
  late final GoRouter _router;

  /// Lets a push message that arrives while the app is in front show as a
  /// SnackBar from outside the widget tree.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  bool get _isPreview => widget.previewUser != null;

  void _syncThemeStyle() {
    _theme.setStyle(
      _authService.appUser?.isAdmin == true ? AppStyle.sepia : AppStyle.kertas,
    );
  }

  void _showForegroundPush() {
    final notification = _push.foregroundMessage.value?.notification;
    if (notification == null) return;
    final title = notification.title ?? '';
    final body = notification.body ?? '';
    final text = [title, body].where((s) => s.trim().isNotEmpty).join('\n');
    if (text.isEmpty) return;
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 6)),
    );
  }

  @override
  void initState() {
    super.initState();
    _preview = context.read<PreviewSession>();
    _push = context.read<PushService>();
    _theme = context.read<ThemeController>();
    LoadErrors.messengerKey = _messengerKey;
    _authService = AuthService(
      auth: widget.auth,
      previewUser: widget.previewUser,
      knownUser: widget.knownUser,
      leavePreview: _preview.close,
    );
    _firestoreService = FirestoreService();
    _notificationService = NotificationService(firestore: _firestoreService);
    _paymentService = PaymentService();
    _materialsStorageService = MaterialsStorageService();
    _questionBankMediaService = QuestionBankMediaService();
    // Owner 2026-11-26: admins work in the Sepia colours, everyone else in
    // Kertas (after a switch app.dart has set the colours before this).
    if (!_isPreview) _authService.addListener(_syncThemeStyle);
    _authService.init();
    _router = AppRouter.create(
      _authService,
      startAt: widget.startAt,
      preview: _isPreview,
    );
    if (!_isPreview) {
      // The device's messages are for the admin, not for the person shown.
      _push.foregroundMessage.addListener(_showForegroundPush);
    }
  }

  @override
  void dispose() {
    if (!_isPreview) widget.keepUser?.call(_authService.appUser);
    _push.foregroundMessage.removeListener(_showForegroundPush);
    if (identical(LoadErrors.messengerKey, _messengerKey)) {
      LoadErrors.messengerKey = null;
    }
    _router.dispose();
    _authService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: _authService),
        Provider<FirestoreService>.value(value: _firestoreService),
        Provider<NotificationService>.value(value: _notificationService),
        Provider<PaymentService>.value(value: _paymentService),
        Provider<MaterialsStorageService>.value(
          value: _materialsStorageService,
        ),
        Provider<QuestionBankMediaService>.value(
          value: _questionBankMediaService,
        ),
      ],
      // Only the app rebuilds on a language or theme change; the router
      // (and so the current page) is kept.
      child: Consumer2<LocaleController, ThemeController>(
        builder: (context, localeController, themeController, _) =>
            MaterialApp.router(
          title: AppConstants.appName,
          scaffoldMessengerKey: _messengerKey,
          // Light / Dark / Device (ThemeController). The palette behind
          // `AppColors` is swapped by the controller before this rebuild.
          theme: AppTheme.light(themeController.style),
          darkTheme: AppTheme.dark(themeController.style),
          themeMode: themeController.mode,
          // UI language: ID | EN toggle (LocaleController). Student, parent
          // and sign-in screens are translated; admin/teacher stay English.
          locale: localeController.locale,
          supportedLocales: LocaleController.supportedLocales,
          // Build 10: English and Indonesian only (lib/l10n/two_language_delegates.dart).
          localizationsDelegates: appLocalizationsDelegates,
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
          builder: (context, child) {
            final scaled = MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(themeController.textSize.scale),
              ),
              // Screens read their colours through `AppColors`, not
              // through Theme.of, so a mode change does not reach them
              // by itself. A new key remounts the page tree in the new
              // colours; the router keeps the current route.
              // Owner 2026-12-15: the "new version" bar above every page.
              // Owner 2026-12-22: under it, the bar of a preview.
              child: AppUpdateBar(
                child: PreviewBar(
                  child: KeyedSubtree(
                    key: ValueKey(
                        'theme-${themeController.style.name}-${themeController.brightness.name}'),
                    // While the saved sign-in is read, a spinner stands in
                    // for the router. The router then starts once, at the
                    // right page: going through /splash left an extra
                    // entry in the browser history, and Back bounced off
                    // it (found 2026-12-14).
                    child: Selector<AuthService, bool>(
                      selector: (_, auth) => auth.isInitializing,
                      builder: (_, loading, page) => loading
                          ? const Scaffold(
                              body: Center(child: CircularProgressIndicator()))
                          : page!,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            );
            if (BuildFlags.useEmulators) {
              // Loud reminder that this build talks to local emulators, so
              // a stale production bundle is never mistaken for it.
              return Banner(
                message: 'EMULATOR',
                location: BannerLocation.topStart,
                color: const Color(0xFFB53A3A),
                child: scaled,
              );
            }
            // Staging (docs/STAGING.md, option B): its own database.
            if (StagingFirebase.isStaging) {
              return Banner(
                message: 'STAGING',
                location: BannerLocation.topStart,
                color: const Color(0xFF2E6B8A),
                child: scaled,
              );
            }
            // The opposite mistake: a live bundle served from a local dev
            // server (flutter run, or build/web rebuilt by the deploy
            // script under a running web-server) talks to the LIVE
            // database. Say so. A preview link (docs/STAGING.md, option
            // A: chinese-tracker--<channel>-<id>.web.app) is the same
            // live database.
            final host = Uri.base.host;
            if (host == 'localhost' ||
                host == '127.0.0.1' ||
                host.contains('--')) {
              return Banner(
                message: 'LIVE DATA',
                location: BannerLocation.topStart,
                color: const Color(0xFF8A5A12),
                child: scaled,
              );
            }
            return scaled;
          },
        ),
      ),
    );
  }
}
