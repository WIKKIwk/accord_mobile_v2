part of 'reliable_scanner_session.dart';

enum ReliableScannerPhase {
  idle,
  starting,
  recovering,
  running,
  stopping,
  suspended,
  error,
  disposed,
}

abstract interface class ReliableScannerDriver {
  bool get isRunning;

  bool get hasCameraPermission;

  Object? get error;

  Future<void> start();

  Future<void> stop();

  Future<void> dispose();
}

class ReliableScannerCoordinator {
  final LinkedHashSet<ReliableScannerSession> _sessions =
      LinkedHashSet<ReliableScannerSession>.identity();
  final Queue<_ScannerReconcileRequest> _requests =
      Queue<_ScannerReconcileRequest>();
  ReliableScannerSession? _owner;
  int _priority = 0;
  bool _draining = false;
  Completer<void>? _idleCompleter;

  Future<void> get settled => _idleCompleter?.future ?? Future<void>.value();

  Future<void> reconcile(
    ReliableScannerSession session, {
    bool promote = false,
  }) {
    _sessions.add(session);
    if (promote) {
      session._priority = ++_priority;
    }

    final request = _ScannerReconcileRequest(session);
    _requests.add(request);
    _idleCompleter ??= Completer<void>();
    _startDrain();
    return request.completed;
  }

  void _startDrain() {
    if (_draining) {
      return;
    }
    _draining = true;
    unawaited(_drain());
  }

  Future<void> _drain() async {
    while (_requests.isNotEmpty) {
      final batch = <_ScannerReconcileRequest>[];
      while (_requests.isNotEmpty) {
        batch.add(_requests.removeFirst());
      }

      try {
        await _reconcileNow();
      } catch (error, stackTrace) {
        for (final request in batch) {
          try {
            request.session._recordCoordinatorError(error);
          } catch (_) {
            // Reporting scanner failure must not block later camera sessions.
          }
        }
        try {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'reliable mobile scanner',
              context: ErrorDescription('while reconciling camera ownership'),
            ),
          );
        } catch (_) {
          // Test bindings and custom FlutterError handlers may rethrow.
        }
      }

      for (final request in batch) {
        request.complete();
      }
    }

    _draining = false;
    final idleCompleter = _idleCompleter;
    _idleCompleter = null;
    if (idleCompleter != null && !idleCompleter.isCompleted) {
      idleCompleter.complete();
    }
  }

  Future<void> _reconcileNow() async {
    ReliableScannerSession? desired;
    for (final session in _sessions) {
      if (!session._shouldRun) {
        continue;
      }
      if (desired == null || session._priority > desired._priority) {
        desired = session;
      }
    }

    final previousOwner = _owner;
    if (previousOwner != null && previousOwner != desired) {
      await previousOwner._stopDriver();
      _owner = null;
    }

    // The mobile_scanner platform is shared by every controller. A retired
    // controller must not be disposed while another controller owns that
    // platform session: older plugin versions would tear down the active
    // controller's camera from the retired controller's dispose call.
    if (_owner == null) {
      final disposedSessions = _sessions
          .where((session) => session._disposed)
          .toList(growable: false);
      for (final session in disposedSessions) {
        await session._disposeDriver();
        _sessions.remove(session);
      }
    }

    if (desired == null || desired._disposed) {
      for (final session in _sessions) {
        if (!session._disposed && session.phase != ReliableScannerPhase.error) {
          session._setPhase(ReliableScannerPhase.suspended);
        }
      }
      return;
    }

    for (final session in _sessions) {
      if (session != desired &&
          !session._disposed &&
          session.phase != ReliableScannerPhase.error) {
        session._setPhase(ReliableScannerPhase.suspended);
      }
    }

    _owner = desired;
    final started = await desired._startDriver(
      forceRestart: desired._forceRestart,
    );
    desired._forceRestart = false;
    if (!started && _owner == desired) {
      _owner = null;
    }
  }
}

class _ScannerReconcileRequest {
  _ScannerReconcileRequest(this.session);

  final ReliableScannerSession session;
  final Completer<void> _completer = Completer<void>();

  Future<void> get completed => _completer.future;

  void complete() {
    if (!_completer.isCompleted) {
      _completer.complete();
    }
  }
}
