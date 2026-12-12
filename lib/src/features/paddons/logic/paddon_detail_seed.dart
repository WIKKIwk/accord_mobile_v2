import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';

/// A validated scan response handed directly to the next route, not a cache.
/// Never reuse it after changing account/server or for a different pallet.
class PaddonDetailSeed {
  PaddonDetailSeed(this.snapshot) : _scope = currentScope;

  final AdminPaddonSnapshot snapshot;
  final Object _scope;
  bool _consumed = false;

  static Object get currentScope => currentSessionReadScope();

  AdminPaddonSnapshot? takeForCode(String code) {
    if (_consumed) return null;
    _consumed = true;
    return _scope == currentScope &&
            code.trim().isNotEmpty &&
            snapshot.paddon.code.trim() == code.trim()
        ? snapshot
        : null;
  }
}
