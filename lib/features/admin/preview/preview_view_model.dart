import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/session/preview_session.dart';
import '../../../core/utils/load_errors.dart';
import '../../../services/preview_service.dart';

/// Preview (owner 2026-12-22): the admin's own preview accounts. Opening one
/// is the preview session's work; this only lists, adds and removes.
class PreviewViewModel extends ChangeNotifier {
  PreviewViewModel({required this.adminUid, required PreviewService service})
      : _service = service;

  final String adminUid;
  final PreviewService _service;

  /// Null until the list has arrived: not the same as having none.
  List<PreviewAccount>? accounts;

  /// The list could not be read.
  String? loadError;

  bool adding = false;
  final Set<String> _removing = {};

  /// The level chosen on a card; it is saved when the preview opens.
  final Map<String, String> _levels = {};
  StreamSubscription<List<PreviewAccount>>? _sub;
  bool _disposed = false;

  bool get atLimit => (accounts?.length ?? 0) >= PreviewService.maxAccounts;
  bool get canAdd => accounts != null && !adding && !atLimit;
  bool isRemoving(String id) => _removing.contains(id);

  String levelOf(PreviewAccount a) => _levels[a.id] ?? a.level;

  /// The levels picked on this page, by account: a sample parent shows them.
  Map<String, String> get pickedLevels => Map.unmodifiable(_levels);

  void setLevel(PreviewAccount a, String level) {
    _levels[a.id] = level;
    _notify();
  }

  void start() {
    _sub?.cancel();
    _sub = _service.watchAccounts(adminUid).noticeErrors('preview accounts').listen((list) {
      accounts = list;
      loadError = null;
      _notify();
    }, onError: (Object e) {
      loadError = friendlyError(e);
      _notify();
    });
  }

  /// Null when it was added, else what went wrong. The list updates itself.
  Future<String?> add({
    required PreviewKind kind,
    String name = '',
    String nameChinese = '',
    String level = '',
  }) async {
    if (!canAdd) return null;
    adding = true;
    _notify();
    try {
      await _service.createAccount(
          kind: kind, name: name, nameChinese: nameChinese, level: level);
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      adding = false;
      _notify();
    }
  }

  /// Null when it was removed, else what went wrong.
  Future<String?> remove(String id) async {
    if (!_removing.add(id)) return null;
    _notify();
    try {
      await _service.removeAccount(id);
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      _removing.remove(id);
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
