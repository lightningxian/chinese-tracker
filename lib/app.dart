import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/session/app_session.dart';
import 'core/session/preview_controller.dart';
import 'core/session/preview_session.dart';
import 'core/theme/app_theme.dart';
import 'services/locale_controller.dart';
import 'services/preview_service.dart';
import 'services/push_service.dart';
import 'services/saved_accounts_service.dart';
import 'services/theme_controller.dart';

/// What belongs to this device and stays while the app runs: the look, the
/// language, the saved sign-ins, push, and the preview switch. All that
/// belongs to a sign-in is in `AppSession`, which a preview replaces
/// (owner 2026-12-22).
class ChineseTrackerApp extends StatefulWidget {
  const ChineseTrackerApp({super.key});

  @override
  State<ChineseTrackerApp> createState() => _ChineseTrackerAppState();
}

class _ChineseTrackerAppState extends State<ChineseTrackerApp> {
  final _savedAccountsService = SavedAccountsService();
  final _pushService = PushService();
  final _localeController = LocaleController();
  final _themeController = ThemeController();

  // Made now, while the app's own Firebase is the active one.
  final _previewService = PreviewService();
  late final _preview = PreviewController(service: _previewService);

  @override
  void initState() {
    super.initState();
    _pushService.init();
    _savedAccountsService.load();
    _localeController.load();
    _themeController.load();
    _preview.addListener(_previewColours);
    // After the first page is on screen, so it does not slow the start.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _preview.clearLeftover());
  }

  /// The colours of the person shown, from the first page on; the admin's
  /// again on the way back.
  void _previewColours() {
    if (_preview.current != null) {
      _themeController.setStyle(AppStyle.kertas);
    } else if (_preview.adminUser?.isAdmin == true) {
      _themeController.setStyle(AppStyle.sepia);
    }
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SavedAccountsService>.value(
          value: _savedAccountsService,
        ),
        ChangeNotifierProvider<LocaleController>.value(
          value: _localeController,
        ),
        ChangeNotifierProvider<ThemeController>.value(
          value: _themeController,
        ),
        ChangeNotifierProvider<PushService>.value(value: _pushService),
        ChangeNotifierProvider<PreviewSession>.value(value: _preview),
        Provider<PreviewService>.value(value: _previewService),
      ],
      child: SessionHost(controller: _preview),
    );
  }
}
