import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/build_flags.dart';
import 'page_reload.dart';

/// A newer build on the server.
@immutable
class AppUpdateInfo {
  const AppUpdateInfo(
      {required this.version, required this.build, this.sha256});

  final String version;
  final int build;

  /// SHA-256 of the APK (Android); the download is checked against it.
  final String? sha256;
}

/// `needsPermission`: Android does not yet let Easy Study install its own
/// update; the bar explains the switch and opens it. `notFinished`: the
/// Android install screen was closed without installing.
enum AppUpdateStage {
  idle,
  needsPermission,
  downloading,
  installing,
  notFinished,
  failed,
}

/// Owner 2026-12-15: "update button inside the app, they don't need to
/// reinstall". The app compares its own build number (the `(330)` in
/// `APP_VERSION`) with the server's:
/// - web: `/version.json` of the same site (written by every web build);
///   Update reloads the page.
/// - Android: `/downloads/easy-study.json` (written by `deploy_web.sh` next
///   to the APK it publishes); Update downloads the APK, checks its SHA-256
///   and opens Android's install screen. Same signing key, so it installs
///   over the old app: sign-in and data stay.
/// Checked a few seconds after start, when the app comes back to the front,
/// every 30 minutes, and from Check for updates on the profile tabs.
class AppUpdateController extends ChangeNotifier with WidgetsBindingObserver {
  AppUpdateController._();

  static final AppUpdateController instance = AppUpdateController._();

  static const apkUrl = 'https://easy-study.id/downloads/easy-study.apk';
  static const apkInfoUrl = 'https://easy-study.id/downloads/easy-study.json';
  static const _every = Duration(minutes: 30);

  /// The build number in `APP_VERSION` ("0.1.88 (330)"); null on a local run.
  static int? get ownBuild => parseBuild(BuildFlags.appVersion);

  @visibleForTesting
  static int? parseBuild(String appVersion) {
    final m = RegExp(r'\((\d+)\)\s*$').firstMatch(appVersion.trim());
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  /// Web and Android builds made by the deploy scripts; never the emulator
  /// bundle or a local run.
  static bool get isWeb => kIsWeb;

  static bool get supported =>
      !BuildFlags.useEmulators &&
      ownBuild != null &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android);

  AppUpdateInfo? available;
  int? _dismissedBuild;
  AppUpdateStage stage = AppUpdateStage.idle;

  /// 0–100 while the APK downloads.
  int progress = 0;
  Timer? _timer;
  bool _started = false;
  DateTime? _lastCheck;

  bool get showsBar =>
      available != null &&
      (available!.build != _dismissedBuild || stage != AppUpdateStage.idle);

  void start() {
    if (_started || !supported) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    Timer(const Duration(seconds: 5), check);
    _timer = Timer.periodic(_every, (_) => check());
  }

  static const _install = MethodChannel('easy_study/install');

  /// Android 8+: may this app install APKs ("Install unknown apps")?
  static Future<bool> _canInstall() async {
    try {
      return await _install.invokeMethod<bool>('canInstall') ?? true;
    } catch (e) {
      debugPrint('canInstall: $e');
      return true; // Let Android's own installer ask.
    }
  }

  /// Opens Android's "Install unknown apps" switch for Easy Study.
  Future<void> allowInstalls() async {
    try {
      await _install.invokeMethod<bool>('openInstallSettings');
    } catch (e) {
      debugPrint('openInstallSettings: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Owner 2026-12-15 (a student's update "broke"): coming back from the
    // switch, the update carries on by itself; coming back from a closed
    // install screen, the bar says so instead of waiting for nothing.
    if (stage == AppUpdateStage.needsPermission) {
      _canInstall().then((ok) {
        if (ok && stage == AppUpdateStage.needsPermission) update();
      });
      return;
    }
    if (stage == AppUpdateStage.installing) {
      stage = AppUpdateStage.notFinished;
      notifyListeners();
      return;
    }
    final last = _lastCheck;
    if (last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 5)) {
      check();
    }
  }

  /// Reads the server's version. Returns the newer build, or null when this
  /// one is the newest (or the server cannot be reached).
  Future<AppUpdateInfo?> check({bool manual = false}) async {
    if (!supported) return null;
    _lastCheck = DateTime.now();
    final own = ownBuild!;
    try {
      final base =
          kIsWeb ? Uri.base.resolve('/version.json') : Uri.parse(apkInfoUrl);
      final url = base.replace(queryParameters: {
        't': '${DateTime.now().millisecondsSinceEpoch}',
      });
      final res = await http.get(url).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final info = parseInfo(jsonDecode(res.body), web: kIsWeb);
      if (info == null || info.build <= own) {
        if (available != null && stage == AppUpdateStage.idle) {
          available = null;
          notifyListeners();
        }
        return null;
      }
      if (manual) _dismissedBuild = null;
      if (available?.build != info.build || manual) {
        available = info;
        notifyListeners();
      }
      return info;
    } catch (e) {
      debugPrint('update check: $e');
      if (manual) rethrow;
      return null;
    }
  }

  /// `version.json` (web: `version`, `build_number` as text) or
  /// `easy-study.json` (Android: `version`, `build`, `sha256`).
  @visibleForTesting
  static AppUpdateInfo? parseInfo(Object? json, {required bool web}) {
    if (json is! Map) return null;
    final version = json['version'];
    final rawBuild = web ? json['build_number'] : json['build'];
    final build = rawBuild is int ? rawBuild : int.tryParse('$rawBuild');
    if (version is! String || build == null) return null;
    final sha = json['sha256'];
    if (!web && (sha is! String || sha.length != 64)) return null;
    return AppUpdateInfo(
        version: version, build: build, sha256: web ? null : sha as String);
  }

  /// Later: hide the bar until a newer build than this one comes out.
  void dismiss() {
    _dismissedBuild = available?.build;
    stage = AppUpdateStage.idle;
    notifyListeners();
  }

  StreamSubscription<OtaEvent>? _download;

  Future<void> update() async {
    final info = available;
    if (info == null) return;
    if (kIsWeb) {
      reloadAppPage();
      return;
    }
    if (stage == AppUpdateStage.downloading) return;
    if (!await _canInstall()) {
      stage = AppUpdateStage.needsPermission;
      notifyListeners();
      return;
    }
    stage = AppUpdateStage.downloading;
    progress = 0;
    notifyListeners();
    await _download?.cancel();
    try {
      _download = OtaUpdate()
          .execute(apkUrl,
              destinationFilename: 'easy-study.apk',
              sha256checksum: info.sha256)
          .listen(_onEvent, onError: (Object e) => _failed('$e'));
    } catch (e) {
      _failed('$e');
    }
  }

  void _onEvent(OtaEvent event) {
    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        progress = int.tryParse(event.value ?? '') ?? progress;
        stage = AppUpdateStage.downloading;
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        stage = AppUpdateStage.installing;
      case OtaStatus.CANCELED:
        stage = AppUpdateStage.idle;
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        stage = AppUpdateStage.needsPermission;
      default:
        _failed('${event.status}: ${event.value}');
        return;
    }
    notifyListeners();
  }

  void _failed(String why) {
    debugPrint('update failed: $why');
    stage = AppUpdateStage.failed;
    notifyListeners();
  }

  /// When the in-app download fails: the browser downloads the APK instead.
  Future<void> openInBrowser() async {
    stage = AppUpdateStage.idle;
    notifyListeners();
    await launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _download?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
