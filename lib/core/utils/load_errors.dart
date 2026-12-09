import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/error_reporter.dart';

/// Review 2026-12-09: a live list that fails (no permission, a missing
/// index, no connection) used to look exactly like an empty list. Now every
/// failure shows a short notice (at most one every 8 seconds) and is
/// recorded under Centre settings → App errors.
abstract final class LoadErrors {
  /// Set by the app (`app.dart`) so notices work from any screen.
  static GlobalKey<ScaffoldMessengerState>? messengerKey;

  static DateTime? _lastNotice;

  static void notice(Object error, StackTrace? stack, {String where = ''}) {
    if (Firebase.apps.isEmpty) return;
    // Lists closing at sign-out fail with permission-denied: not a problem.
    if (FirebaseAuth.instance.currentUser == null) return;
    ErrorReporter.report(error, stack, where: 'load $where'.trim());
    final now = DateTime.now();
    final last = _lastNotice;
    if (last != null && now.difference(last).inSeconds < 8) return;
    _lastNotice = now;
    messengerKey?.currentState?.showSnackBar(
      SnackBar(
        content: Text(_l10n().loadErrorNotice),
        duration: const Duration(seconds: 6),
      ),
    );
  }
}

AppLocalizations _l10n() {
  final code = (Intl.defaultLocale ?? 'en').split(RegExp('[_-]')).first;
  try {
    return lookupAppLocalizations(Locale(code == 'id' ? 'id' : 'en'));
  } catch (_) {
    return lookupAppLocalizations(const Locale('en'));
  }
}

extension LoadErrorNotice<T> on Stream<T> {
  /// Passes values and errors through unchanged, and shows a notice for an
  /// error (see [LoadErrors]).
  Stream<T> noticeErrors([String where = '']) => transform(
        StreamTransformer<T, T>.fromHandlers(
          handleError: (error, stack, sink) {
            LoadErrors.notice(error, stack, where: where);
            sink.addError(error, stack);
          },
        ),
      );
}

/// A sentence for people instead of a raw exception (review 2026-12-09).
/// Messages our own code wrote (functions, services) are kept; Firebase codes
/// become plain words; anything unexpected becomes a general sentence and is
/// recorded for the admin.
String friendlyError(Object? error) {
  final l = _l10n();
  if (error == null) return l.errorGeneric;
  if (error is FirebaseFunctionsException) {
    final msg = (error.message ?? '').trim();
    if (msg.isNotEmpty && error.code != 'internal' && msg.toUpperCase() != 'INTERNAL') {
      return msg;
    }
    return _byCode(error.code, l);
  }
  if (error is FirebaseAuthException) {
    final msg = (error.message ?? '').trim();
    return msg.isNotEmpty ? msg : l.errorGeneric;
  }
  if (error is FirebaseException) return _byCode(error.code, l);
  if (error is StateError) return error.message;
  if (error is ArgumentError) return '${error.message ?? l.errorGeneric}';
  if (error is FormatException) return error.message;
  if (error is TimeoutException) return l.errorNetwork;
  if (error is Exception) {
    final text = error.toString().replaceFirst(RegExp(r'^[A-Za-z]*Exception: '), '').trim();
    if (text.isNotEmpty && !text.startsWith('Instance of')) return text;
    return l.errorGeneric;
  }
  // Programming errors (TypeError, RangeError…): never shown raw.
  ErrorReporter.report(error, StackTrace.current, where: 'friendlyError');
  return l.errorGeneric;
}

String _byCode(String code, AppLocalizations l) => switch (code) {
      'permission-denied' || 'unauthenticated' => l.errorPermission,
      'unavailable' || 'deadline-exceeded' || 'network-request-failed' => l.errorNetwork,
      'not-found' || 'object-not-found' => l.errorNotFound,
      'resource-exhausted' => l.errorBusy,
      'failed-precondition' => l.errorPrecondition,
      _ => l.errorGeneric,
    };
