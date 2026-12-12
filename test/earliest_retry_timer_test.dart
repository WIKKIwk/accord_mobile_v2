import 'package:accord_mobile_v2/src/core/timers/earliest_retry_timer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('earlier deadlines supersede later ones without double firing',
      (tester) async {
    final timer = EarliestRetryTimer();
    final calls = <int>[];
    for (final seconds in [5, 1, 3]) {
      timer.schedule(
          Duration(seconds: seconds), () async => calls.add(seconds));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(calls, [1]);
    await tester.pump(const Duration(seconds: 6));
    expect(calls, [1]);
  });

  testWidgets('queues cancel independently and a callback can re-arm itself',
      (tester) async {
    final media = EarliestRetryTimer();
    final messages = EarliestRetryTimer();
    final calls = <String>[];
    const wait = Duration(milliseconds: 50);
    media.schedule(wait, () async => calls.add('media'));
    messages.schedule(wait, () async {
      calls.add('message');
      messages.schedule(wait, () async => calls.add('next'));
    });
    media.cancel();
    await tester.pump(wait);
    expect(calls, ['message']);
    media.schedule(wait, () async => calls.add('new media'));
    await tester.pump(wait);
    expect(calls, ['message', 'next', 'new media']);
  });
}
