import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Owner 2026-12-16: tests and exercises cannot be screenshotted or screen
/// recorded in the Android app (Android's FLAG_SECURE, set in
/// `MainActivity.kt`). Each open screen holds the guard; it lifts when the
/// last one closes. On the web and on iPhone nothing happens: a browser
/// cannot block screenshots and iOS does not let apps do it.
class ScreenGuard {
  ScreenGuard._();

  static const _channel = MethodChannel('easy_study/secure');
  static final Set<Object> _holders = {};

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @visibleForTesting
  static bool get active => _holders.isNotEmpty;

  static void hold(Object holder) {
    final was = _holders.isNotEmpty;
    _holders.add(holder);
    if (!was) _set(true);
  }

  static void release(Object holder) {
    if (!_holders.remove(holder)) return;
    if (_holders.isEmpty) _set(false);
  }

  static void _set(bool on) {
    if (!_supported) return;
    _channel.invokeMethod<bool>('set', on).catchError((Object _) => false);
  }
}
