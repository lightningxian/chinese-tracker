import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Owner 2026-12-16: a test part that is running is never left by
/// accident. While a test screen holds the guard, the browser's Back button
/// (an iPhone edge swipe), Android's back gesture and any link inside the
/// student's (or visitor's) area keep the test on screen and the screen says
/// why. The clock runs on the server, so leaving would only cost time.
/// Kept outside the deferred page groups: the router reads it.
class LeaveGuard {
  LeaveGuard._();

  static Object? _holder;
  static String? _at;
  static VoidCallback? _onHeld;

  /// The address of the running test, if any.
  static String? get holding => _at;

  /// [holder] (the test screen) holds [at] until it calls [release].
  static void hold(Object holder, String at, VoidCallback onHeld) {
    _holder = holder;
    _at = at;
    _onHeld = onHeld;
  }

  static void release(Object holder) {
    if (!identical(_holder, holder)) return;
    _holder = null;
    _at = null;
    _onHeld = null;
  }

  /// Router redirect: a move inside the same area while a test runs goes
  /// back to the test. Signing out (other areas) is never held.
  static String? redirect(Uri to) {
    final at = _at;
    if (at == null) return null;
    final here = Uri.parse(at).path;
    if (to.path == here) return null;
    final area = here.startsWith('/placement') ? '/placement' : '/student';
    if (!to.path.startsWith(area)) return null;
    _notify();
    return at;
  }

  /// Route `onExit` (a pop: Android back, the app's own back): refused
  /// while the test runs.
  static FutureOr<bool> onExit(BuildContext context, GoRouterState state) {
    if (_at == null) return true;
    _notify();
    return false;
  }

  static void _notify() {
    final cb = _onHeld;
    if (cb != null) scheduleMicrotask(cb);
  }
}
