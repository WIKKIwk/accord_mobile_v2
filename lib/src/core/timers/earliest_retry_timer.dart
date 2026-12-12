import 'dart:async';

/// Coalesces requests for one queue without postponing an earlier retry.
class EarliestRetryTimer {
  Timer? _timer;
  DateTime? _deadline;

  void schedule(Duration delay, Future<void> Function() retry) {
    final target = DateTime.now().add(delay);
    final current = _deadline;
    if (current != null && !target.isBefore(current)) return;
    _timer?.cancel();
    _deadline = target;
    _timer = Timer(delay, () {
      _timer = null;
      _deadline = null;
      unawaited(retry());
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
  }
}
