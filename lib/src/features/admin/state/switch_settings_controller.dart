import 'package:flutter/foundation.dart';

import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';

/// One setting group per session. Ignore late results after a profile change.
class SwitchSettingsController<T extends Object> extends ChangeNotifier {
  SwitchSettingsController(this._read) : _scope = currentSessionReadScope();

  final Future<T> Function() _read;
  final String _scope;
  T? _value;
  bool _busy = false;
  bool _loadFailed = false;
  bool _disposed = false;

  T? get value => _value;
  bool get busy => _busy;
  bool get loadFailed => _loadFailed;
  bool get canManage =>
      !_disposed &&
      AppSession.instance.workspaceProfile?.isAdminOrBrigader == true &&
      currentSessionReadScope() == _scope;

  Future<void> _refresh() async {
    _loadFailed = false;
    try {
      final result = await _read();
      if (canManage) _value = result;
    } catch (_) {
      if (canManage) _loadFailed = true;
    }
  }

  Future<void> load() async {
    if (busy || !canManage) return;
    _busy = true;
    _loadFailed = false;
    notifyListeners();
    await _refresh();
    _finish();
  }

  Future<void> save(
    Future<T> Function() write, {
    required ValueChanged<bool> onResult,
  }) async {
    if (busy || !canManage || loadFailed || value == null) return;
    _busy = true;
    notifyListeners();
    try {
      final T result;
      try {
        result = await write();
      } catch (_) {
        if (!canManage) return;
        onResult(false);
        // The server may have completed the write before the client timed out.
        await _refresh();
        return;
      }
      if (!canManage) return;
      _value = result;
      onResult(true);
    } finally {
      _finish();
    }
  }

  void _finish() {
    _busy = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
