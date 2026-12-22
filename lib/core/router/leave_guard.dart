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

  /// The move being made goes to another area (signing out, an account
  /// switched off): [redirect] sees where it goes, [onExit] does not.
  static bool _elsewhere = false;
  static bool _telling = false;

  /// The address of the running test, if any.
  static String? get holding => _at;

  /// [holder] (the test screen) holds [at] until it calls [release].
  static void hold(Object holder, String at, VoidCallback onHeld) {
    _holder = holder;
    _at = at;
    _onHeld = onHeld;
    // Still on screen: no move took the test away.
    _elsewhere = false;
  }

  static void release(Object holder) {
    if (!identical(_holder, holder)) return;
    _holder = null;
    _at = null;
    _onHeld = null;
    _elsewhere = false;
  }

  /// Router redirect: a move inside the same area while a test runs goes
  /// back to the test. Signing out (other areas) is never held.
  static String? redirect(Uri to) {
    _elsewhere = false;
    final at = _at;
    if (at == null) return null;
    final here = Uri.parse(at).path;
    if (to.path == here) return null;
    final area = here.startsWith('/placement') ? '/placement' : '/student';
    if (!to.path.startsWith(area)) {
      _elsewhere = true;
      return null;
    }
    _notify();
    return at;
  }

  /// Route `onExit`: a pop (Android back, the app's own back) is refused
  /// while the test runs. The router also asks here for every move by
  /// address, right after [redirect]: one that goes elsewhere passes, or a
  /// student who signs out would stay on the test.
  static FutureOr<bool> onExit(BuildContext context, GoRouterState state) {
    if (_at == null || _elsewhere) return true;
    _notify();
    return false;
  }

  static void _notify() {
    // Said once the move is decided: one Back may be refused twice (redirect,
    // then onExit), and signing out passes the student's home on its way to
    // the sign-in page.
    if (_onHeld == null || _telling) return;
    _telling = true;
    scheduleMicrotask(() {
      _telling = false;
      if (!_elsewhere) _onHeld?.call();
    });
  }
}
