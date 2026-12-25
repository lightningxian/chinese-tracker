import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_user.dart';
import '../../services/preview_service.dart';
import '../utils/load_errors.dart';
import 'active_firebase.dart';
import 'preview_firebase.dart';
import 'preview_session.dart';

/// Opens and closes a preview (owner 2026-12-22). The pages live in a session
/// tree (`AppSession`); a switch replaces the whole tree, with a plain loading
/// page in between, so no page, list or service of one side meets the
/// Firebase of the other.
class PreviewController extends PreviewSession {
  PreviewController({PreviewService? service, PreviewFirebase? firebase})
      : _service = service ?? PreviewService(),
        _firebase = firebase ?? PreviewFirebase();

  final PreviewService _service;
  final PreviewFirebase _firebase;

  PreviewInfo? _current;
  @override
  PreviewInfo? get current => _current;

  bool _busy = false;
  @override
  bool get busy => _busy;

  /// The loading page is on screen instead of a session tree.
  bool get switching => _switching;
  bool _switching = false;

  /// Counts the switches: the key of the session tree.
  int get sessionNo => _sessionNo;
  int _sessionNo = 0;

  /// Who the preview shows; null in the admin's own app.
  AppUser? get user => _user;
  AppUser? _user;

  /// The admin's own profile, left here by the admin's app when a preview
  /// opens, so coming back does not depend on the connection.
  AppUser? adminUser;

  /// Where the session tree starts; null = the address bar decides (the
  /// first start of the app).
  String? get startAt => _startAt;
  String? _startAt;

  PreviewStart? _start;
  String _returnTo = '/admin';
  StreamSubscription<PreviewEnd>? _watch;
  StreamSubscription<String?>? _adminWatch;
  Timer? _timeUp;
  Future<void>? _closing;

  PreviewEnd? _end;
  @override
  PreviewEnd? takeEnd() {
    final end = _end;
    _end = null;
    return end;
  }

  @override
  Future<void> open({
    String? accountId,
    String? viewUid,
    String? level,
    Map<String, String> childLevels = const {},
    required String returnTo,
  }) async {
    if (_busy || _current != null) return;
    _busy = true;
    notifyListeners();
    try {
      // The last preview may still be closing, with a new password for the
      // same account.
      await _closing;
      final admin = _firebase.adminUid;
      Future<PreviewStart> start() =>
          _service.start(
              accountId: accountId,
              viewUid: viewUid,
              level: level,
              childLevels: childLevels);
      var started = await start();
      ({FirebaseApp app, AppUser user}) signedIn;
      try {
        await _markSignedIn(true);
        try {
          signedIn = await _firebase.signIn(started);
        } on FirebaseAuthException {
          // Closed in another tab at this very moment: that changed the
          // password. One more time, with a new one.
          started = await start();
          signedIn = await _firebase.signIn(started);
        }
        // The admin signed out while this was opening.
        if (admin == null || _firebase.adminUid != admin) {
          throw FirebaseAuthException(code: 'no-current-user');
        }
      } catch (_) {
        _closing = _finish(started);
        rethrow;
      }

      _start = started;
      _returnTo = returnTo;
      _end = null;
      await _switchTo(() {
        ActiveFirebase.use(signedIn.app);
        _user = signedIn.user;
        _current = PreviewInfo(
          kind: started.kind,
          name: signedIn.user.staffLabel,
          level: started.kind == PreviewKind.student
              ? signedIn.user.level ?? ''
              : '',
          viewUid: started.viewUid,
          expiresAt: started.expiresAt,
        );
        _startAt = '/${started.kind.name}';
      });
      _watchEnd(started, admin);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  Future<void> close() => _close(null);

  Future<void> _close(PreviewEnd? end) async {
    final start = _start;
    if (_busy || start == null) return;
    _busy = true;
    _start = null;
    unawaited(_watch?.cancel());
    unawaited(_adminWatch?.cancel());
    _timeUp?.cancel();
    await _switchTo(() {
      ActiveFirebase.use(null);
      _current = null;
      _user = null;
      _end = end;
      _startAt = _returnTo;
    });
    // Only now: the preview's lists are gone, and Back need not wait for it.
    _closing = _finish(start);
    _busy = false;
    notifyListeners();
  }

  /// The only place that changes the Firebase the pages talk to.
  Future<void> _switchTo(VoidCallback change) async {
    LoadErrors.quiet = true;
    _switching = true;
    notifyListeners();
    // After this frame the old pages are gone and their lists are closed.
    await WidgetsBinding.instance.endOfFrame;
    change();
    _sessionNo++;
    _switching = false;
    notifyListeners();
    await WidgetsBinding.instance.endOfFrame;
    LoadErrors.quiet = false;
  }

  void _watchEnd(PreviewStart start, String admin) {
    _watch = _firebase.watchEnd(start).listen(_close,
        // The rules refuse a preview that is over.
        onError: (Object _) => _close(PreviewEnd.ended));
    // Signed out in another tab: this one must not stay open on someone's
    // data (owner 2026-12-22).
    _adminWatch = _firebase.adminUidChanges.listen((uid) {
      if (uid != admin) _close(PreviewEnd.ended);
    });
    // A device whose clock is wrong still gets a preview, and never longer
    // than the four hours the server allows.
    var left = start.expiresAt.difference(DateTime.now());
    if (left <= Duration.zero || left > _longest) left = _longest;
    _timeUp = Timer(left, () => _close(PreviewEnd.ended));
  }

  static const _longest = Duration(hours: 4);

  /// Best effort: without a connection the server closes it by itself when
  /// the time is up.
  Future<void> _finish(PreviewStart start) => Future.wait([
        _quietly(() => _service.stop(id: start.id, session: start.session)),
        _quietly(() async {
          await _firebase.signOut();
          await _markSignedIn(false);
        }),
      ]);

  static Future<void> _quietly(Future<void> Function() work) async {
    try {
      await work().timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('Preview: not closed cleanly: ${e.runtimeType}');
    }
  }

  static const _signedInKey = 'preview_signed_in';

  /// Noted on the device while a preview is signed in, so only a device that
  /// was killed in one has something to clear. Not on the web: there the
  /// sign-in is gone with the tab.
  Future<void> _markSignedIn(bool on) async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      on ? await prefs.setBool(_signedInKey, true) : await prefs.remove(_signedInKey);
    } catch (e) {
      debugPrint('Preview: mark not saved: ${e.runtimeType}');
    }
  }

  /// At the start of the app: signs out a preview that was open when the app
  /// was killed. Nothing waits for it, but a new preview does.
  void clearLeftover() {
    if (kIsWeb) return;
    _closing = _quietly(() async {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_signedInKey) != true) return;
      await _firebase.signOutLeftover();
      await _markSignedIn(false);
    });
  }

  @override
  void dispose() {
    _watch?.cancel();
    _adminWatch?.cancel();
    _timeUp?.cancel();
    super.dispose();
  }
}
