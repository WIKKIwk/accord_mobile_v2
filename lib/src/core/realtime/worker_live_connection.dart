import 'dart:async';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../api/mobile_api.dart' show MobileApiException;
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
