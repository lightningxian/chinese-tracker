import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/error_reporter.dart';
import '../session/active_firebase.dart';

/// Review 2026-12-09: a live list that fails (no permission, a missing
/// index, no connection) used to look exactly like an empty list. Now every
/// failure shows a short notice (at most one every 8 seconds) and is
/// recorded under Centre settings → App errors.
abstract final class LoadErrors {
  /// Set by the app (`app.dart`) so notices work from any screen.
  static GlobalKey<ScaffoldMessengerState>? messengerKey;

  static DateTime? _lastNotice;

  /// True while the preview session swaps the pages (owner 2026-12-22): the
  /// lists of the side being left close with an error, which is no problem.
  static bool quiet = false;

  // Replaced in tests, which have no Firebase app.
  @visibleForTesting
  static bool Function() signedIn = _signedIn;
  @visibleForTesting
  static void Function(Object error, StackTrace? stack, {required String where})
      report = ErrorReporter.report;

  static bool _signedIn() =>
      Firebase.apps.isNotEmpty && ActiveFirebase.auth.currentUser != null;

  @visibleForTesting
  static void reset() {
    quiet = false;
    _lastNotice = null;
    signedIn = _signedIn;
    report = ErrorReporter.report;
  }

  static void notice(Object error, StackTrace? stack, {String where = ''}) {
    if (quiet) return;
    // Lists closing at sign-out fail with permission-denied: not a problem.
    if (!signedIn()) return;
    // What a preview may not open is refused on purpose: nothing to report.
    final refused = refusedInPreview(error);
    if (!refused) report(error, stack, where: 'load $where'.trim());
    final now = DateTime.now();
    final last = _lastNotice;
    if (last != null && now.difference(last).inSeconds < 8) return;
    _lastNotice = now;
    messengerKey?.currentState?.showSnackBar(
      SnackBar(
        content: Text(
            refused ? _l10n().previewNotAllowed : _l10n().loadErrorNotice),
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
  if (refusedInPreview(error)) return l.previewNotAllowed;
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

/// The words of a function error that a service turns into its own exception:
/// the server's, but in the app's language when it is only a preview (owner
/// 2026-12-22).
String serverMessage(FirebaseFunctionsException e, String fallback) =>
    refusedInPreview(e) ? _l10n().previewNotAllowed : e.message ?? fallback;

String _byCode(String code, AppLocalizations l) => switch (code) {
      'permission-denied' || 'unauthenticated' => l.errorPermission,
      'unavailable' || 'deadline-exceeded' || 'network-request-failed' => l.errorNetwork,
      'not-found' || 'object-not-found' => l.errorNotFound,
      'resource-exhausted' => l.errorBusy,
      'failed-precondition' => l.errorPrecondition,
      _ => l.errorGeneric,
    };
