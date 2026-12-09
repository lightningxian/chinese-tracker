import 'dart:async';

import 'package:flutter/widgets.dart';

import '../utils/load_errors.dart';

/// The newest value of each of a page's live lists (owner 2026-12-01: faster
/// dashboards). Every stream is opened once, all at the same time, when the
/// widget appears, and kept until it goes away. Nested StreamBuilders opened
/// them one after another (each waited for the one above) and closed and
/// reopened the inner ones whenever an outer list changed.
///
/// Give it a `key` that changes when the streams must be opened again (for
/// example the signed-in teacher's id).
class LiveValues extends StatefulWidget {
  const LiveValues({super.key, required this.streams, required this.builder});

  /// Name → how to open that stream. Called once per name.
  final Map<String, Stream<Object?> Function()> streams;

  final Widget Function(BuildContext context, LiveSnapshot live) builder;

  @override
  State<LiveValues> createState() => _LiveValuesState();
}

/// What [LiveValues] has received so far.
class LiveSnapshot {
  const LiveSnapshot._(this._values);

  final Map<String, Object?> _values;

  /// Whether [name] has sent its first value (or failed).
  bool has(String name) => _values.containsKey(name);

  /// The newest value of [name], or [fallback] before the first one (or
  /// after an error).
  T get<T>(String name, T fallback) {
    final v = _values[name];
    return v is T ? v : fallback;
  }
}

class _LiveValuesState extends State<LiveValues> {
  final _values = <String, Object?>{};
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    widget.streams.forEach((name, open) {
      _subs.add(open().listen(
        (v) {
          if (mounted) setState(() => _values[name] = v);
        },
        // A list that fails shows as empty instead of waiting forever.
        // Review 2026-12-09: the failure is shown and recorded too.
        onError: (Object error, StackTrace stack) {
          LoadErrors.notice(error, stack, where: name);
          if (mounted) setState(() => _values[name] = null);
        },
      ));
    });
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, LiveSnapshot._(Map.unmodifiable(_values)));
}
