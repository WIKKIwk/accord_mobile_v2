import 'dart:async';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../api/mobile_api.dart' show MobileApiException, RawSplitResync;
import 'live_upgrade_failure.dart';
import '../cache/production_snapshot_store.dart';
import '../session/session_read_scope.dart';
import '../session/state/app_session.dart';
import '../network/live_reconnect_delay.dart';

bool isWorkerConnectionError(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    (error is MobileApiException &&
        (error.statusCode == 408 ||
            error.statusCode == 429 ||
            (error.statusCode ?? 0) >= 500));

bool canRetryWorkerRead(Object error) =>
    error is! MobileApiException ||
    (error.statusCode != 401 &&
        error.statusCode != 403 &&
        error.code != 'unauthorized' &&
        error.code != 'forbidden' &&
        error.code != 'production_map_snapshot_contract_invalid');

/// One foreground worker subscription. Stopping must also interrupt a pending
/// handshake or retry without waiting for a native socket to finish closing.
class WorkerLiveConnection {
  StreamSubscription<Object>? _subscription;
  Completer<void>? _finished;
  Completer<void>? _reconnect;
  Timer? _timer;
  int _attempt = 0;

  bool get subscribed => _subscription != null;

  void stop() {
    _timer?.cancel();
    for (final waiter in [_reconnect, _finished]) {
      if (waiter != null && !waiter.isCompleted) waiter.complete();
    }
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  void resetRetry() => _attempt = 0;

  Future<void> retry() {
    final base = liveReconnectDelay(_attempt++);
    final delay = Duration(
        milliseconds:
            (base.inMilliseconds * (0.5 + Random().nextDouble() * 0.5))
                .round());
    final waiter = _reconnect = Completer<void>();
    _timer = Timer(delay, waiter.complete);
    return waiter.future;
  }

  Future<void> run({
    required bool Function() active,
    required Future<void> Function() connectOnce,
    required Future<bool> Function(Object?) onDisconnect,
  }) async {
    while (active()) {
      Object? failure;
      try {
        await connectOnce();
      } catch (error) {
        failure = error;
      }
      if (!active() || !await onDisconnect(failure) || !active()) return;
      await retry();
    }
  }

  Future<void> watch<T extends Object>({
    required bool Function() active,
    required Stream<T> Function() source,
    required void Function(T) apply,
    required Future<bool> Function(Object?) onDisconnect,
  }) =>
      run(
        active: active,
        connectOnce: () => connect<T>(
          source: source,
          onMessage: (message, _, timer) {
            if (!active()) return;
            timer.cancel();
            resetRetry();
            apply(message);
          },
        ),
        onDisconnect: onDisconnect,
      );

  Future<void> connect<T extends Object>({
    required Stream<T> Function() source,
    required void Function(T, Completer<void>, Timer) onMessage,
    bool Function()? awaitingFirst,
  }) async {
    unawaited(_subscription?.cancel());
    final done = _finished = Completer<void>();
    final timer = Timer(const Duration(seconds: 10), () {
      if (!done.isCompleted && (awaitingFirst?.call() ?? true)) {
        done.completeError(TimeoutException('First production snapshot'));
      }
    });
    StreamSubscription<T>? subscription;
    try {
      subscription = source().listen((message) {
        if (!done.isCompleted) onMessage(message, done, timer);
      }, onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.completeError(error, stack);
      }, onDone: () {
        if (!done.isCompleted) done.complete();
      }, cancelOnError: false);
      if (identical(_finished, done)) _subscription = subscription;
      await done.future;
    } finally {
      timer.cancel();
      if (identical(_subscription, subscription)) _subscription = null;
      unawaited(subscription?.cancel());
      if (identical(_finished, done)) _finished = null;
    }
  }
}

/// Wait only while the stream has not yet confirmed a committed action.
class WorkerActionReconcile {
  Timer? _timer;
  bool Function()? _confirmed;
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _confirmed = null;
  }

  void expect(
      {required bool Function() confirmed, required void Function() reload}) {
    if (confirmed()) return;
    _confirmed = confirmed;
    _timer ??= Timer(const Duration(seconds: 2), () {
      final done = _confirmed!();
      cancel();
      if (!done) reload();
    });
  }
}

Timer workerQueueSearch(String value, void Function(String) apply) => Timer(
    const Duration(milliseconds: 350),
    () => apply(String.fromCharCodes(value.trim().runes.take(120))));

class WorkerWindowCache {
  WorkerWindowCache(this.key);

  static Timer scheduleSave(Timer? pending, void Function() save) {
    pending?.cancel();
    return Timer(const Duration(milliseconds: 400), save);
  }

  Future<Map<String, dynamic>?> read() async {
    if (!_valid) return null;
    final value =
        await ProductionSnapshotStore.instance.read(scope: _scope, key: key);
    return _valid ? value : null;
  }

  final String key;
  final _scope = currentSessionReadScope();
  final _generation = ProductionSnapshotStore.instance.generation;
  bool get _valid =>
      AppSession.instance.isLoggedIn &&
      !AppSession.instance.isTestModeSession &&
      _scope == currentSessionReadScope() &&
      _generation == ProductionSnapshotStore.instance.generation;

  Future<void> restore(void Function(Map<String, dynamic>) apply) async {
    if (!_valid) return;
    try {
      final data = await read();
      if (data != null && _valid) apply(data);
    } catch (_) {
      discard();
    }
  }

  void save(Map<String, dynamic> data) {
    if (_valid) {
      unawaited(ProductionSnapshotStore.instance
          .write(scope: _scope, key: key, value: data));
    }
  }

  void discard() {
    if (_valid) {
      unawaited(
          ProductionSnapshotStore.instance.remove(scope: _scope, key: key));
    }
  }
}

/// A preparation worker's REST baseline and its resumable live projection.
/// Only validated snapshots may authorize work or advance the cached cursor.
class WorkerListSync<T extends Object> {
  final connection = WorkerLiveConnection();
  final actions = WorkerActionReconcile();
  T? current;
  int _generation = 0;
  bool _validated = false;
  Timer? _recovery;
  Timer? _cacheSave;

  void stop() {
    _generation++;
    _cacheSave?.cancel();
    _recovery?.cancel();
    _recovery = null;
    actions.cancel();
    connection.stop();
  }

  void clear() {
    stop();
    _validated = false;
    current = null;
  }

  void follow({
    required T initial,
    WorkerWindowCache? cache,
    required bool Function() active,
    required Stream<T> Function(T) source,
    required Map<String, dynamic> Function(T) encode,
    required void Function(T) apply,
    required Future<void> Function() reload,
    required void Function() denied,
    bool restored = false,
  }) {
    stop();
    final generation = _generation;
    bool valid() => active() && generation == _generation;
    current = initial;
    _validated = !restored;
    void recover() {
      _recovery ??= Timer(const Duration(seconds: 2), () {
        _recovery = null;
        if (valid()) unawaited(reload());
      });
    }

    var consecutiveFailures = 0;
    if (restored) recover();
    unawaited(connection.watch<T>(
      active: valid,
      source: () => source(current!),
      apply: (value) {
        _recovery?.cancel();
        _recovery = null;
        consecutiveFailures = 0;
        final changed = !identical(value, current);
        current = value;
        if (changed || !_validated) {
          _validated = true;
          apply(value);
          if (changed && cache != null) {
            _cacheSave = WorkerWindowCache.scheduleSave(_cacheSave, () {
              if (valid()) cache.save(encode(value));
            });
          }
        }
      },
      onDisconnect: (error) async {
        final status = switch (error) {
          MobileApiException e => e.statusCode,
          LiveUpgradeFailure e => e.status,
          _ => null,
        };
        if (status == 401 || status == 403) {
          cache?.discard();
          clear();
          denied();
          return false;
        }
        if (error is RawSplitResync) {
          cache?.discard();
          await reload();
          return false;
        }
        if (error != null && !canRetryWorkerRead(error)) return false;
        // Allow the first reconnect to replay the cursor before falling back.
        if (++consecutiveFailures >= 2 || error is TimeoutException) recover();
        return true;
      },
    ));
  }
}
