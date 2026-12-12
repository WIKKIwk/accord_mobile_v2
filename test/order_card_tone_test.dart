import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/logic/apparatus_queue_state.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_card_tone.dart';
import 'package:accord_mobile_v2/src/features/production/logic/worker/order_card_tone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('issues have priority over holds and queue activity', () {
    expect(
      resolveOrderCardTone(
        orderStatus:
            const AdminProductionOrderStatusDetail(completedWithIssueCount: 1),
        orderControl: AdminOrderControlState.frozen,
        orderActivityState: OrderQueueActivityState.inProgress,
      ),
      OrderCardTone.issue,
    );
    expect(
        resolveOrderCardTone(
            orderControl: AdminOrderControlState.freezeRequested),
        OrderCardTone.frozen);
  });

  test('apparatus status is local while order-wide warnings stay visible', () {
    const active = AdminProductionOrderStatusDetail(orderStatus: 'in_progress');
    expect(
      resolveApparatusOrderCardTone(
          orderStatus: active, apparatusState: ApparatusQueueOrderState.paused),
      OrderCardTone.paused,
    );
    expect(
      resolveWorkerOrderCardTone(
        workActivity: null,
        workerRole: 'operator',
        workerRef: 'test',
        orderStatus: active,
        apparatusState: ApparatusQueueOrderState.paused,
        orderControl: AdminOrderControlState.frozen,
      ),
      OrderCardTone.frozen,
    );
  });

  test('a passed trial only affects a print preflight', () {
    for (final state in ApparatusQueueOrderState.values) {
      final before = resolveOrderCardTone(apparatusState: state);
      final passed = resolveOrderCardTone(
          apparatusState: state, printPreflightPassed: true);
      if (state == ApparatusQueueOrderState.printPreflight) {
        expect(before, OrderCardTone.printPreflight);
        expect(passed, OrderCardTone.printPreflightPassed);
      } else {
        expect(passed, before);
      }
    }
    expect(
        orderPrintPreflightPassed(
          orderId: 'O',
          queueStates: const {
            'A': {'O': 'print_preflight'}
          },
          controls: const {},
        ),
        isFalse);
  });

  test(
      'server sequence states keep their labels and unknown values stay neutral',
      () {
    for (final entry in const {
      'issue': OrderCardTone.issue,
      'frozen': OrderCardTone.frozen,
      'paused': OrderCardTone.paused,
      'in_progress': OrderCardTone.inProgress,
      'print_preflight': OrderCardTone.printPreflight,
      'print_preflight_passed': OrderCardTone.printPreflightPassed,
      'waiting_next_stage': OrderCardTone.waitingNextStage,
      'completed': OrderCardTone.completed,
      'unknown': OrderCardTone.neutral,
    }.entries) {
      expect(sequenceOrderCardTone(entry.key), entry.value);
    }
  });
}
