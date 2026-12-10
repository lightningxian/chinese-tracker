import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../utils/emulator_guard.dart' show reloadPage;

/// Build 10 (2026-12-10): the screens of each role are separate downloads on
/// the web (`deferred as` imports in app_router.dart). This keeps track of
/// which groups are in and loads each one once, however many pages ask.
class DeferredLibraries {
  DeferredLibraries._();

  static final Set<String> _done = {};
  static final Map<String, Future<void>> _pending = {};

  static bool isLoaded(Iterable<String> ids) => ids.every(_done.contains);

  /// Loads every group of [libs] not loaded yet. A failed load is
  /// forgotten, so the next call tries again.
  static Future<void> load(Map<String, Future<void> Function()> libs) =>
      Future.wait([
        for (final e in libs.entries)
          if (!_done.contains(e.key))
            _pending.putIfAbsent(
              e.key,
              () => e.value().then(
                (_) => _done.add(e.key),
                onError: (Object error, StackTrace stack) {
                  _pending.remove(e.key);
                  Error.throwWithStackTrace(error, stack);
                },
              ),
            ),
      ]);
}

/// Shows [builder]'s page once its groups ([libs]) are loaded: at once when
/// they already are, else a spinner first. If the download fails (offline,
/// or a new version went live while the tab was open) it says so and offers
/// to try again (a fresh page load on the web).
class DeferredPage extends StatefulWidget {
  const DeferredPage({super.key, required this.libs, required this.builder});

  final Map<String, Future<void> Function()> libs;
  final WidgetBuilder builder;

  @override
  State<DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<DeferredPage> {
  Future<void>? _loading;

  @override
  void initState() {
    super.initState();
    if (!DeferredLibraries.isLoaded(widget.libs.keys)) {
      _loading = DeferredLibraries.load(widget.libs);
    }
  }

  void _retry() {
    if (kIsWeb) {
      reloadPage();
      return;
    }
    setState(() => _loading = DeferredLibraries.load(widget.libs));
  }

  @override
  Widget build(BuildContext context) {
    final loading = _loading;
    if (loading == null || DeferredLibraries.isLoaded(widget.libs.keys)) {
      return widget.builder(context);
    }
    return FutureBuilder<void>(
      future: loading,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          debugPrint('deferred page: ${snap.error}');
          final l = context.l10n;
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text(l.pageLoadFailed, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _retry,
                      child: Text(l.exercisePlayTryAgain),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return widget.builder(context);
      },
    );
  }
}
