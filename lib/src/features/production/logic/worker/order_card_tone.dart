import '../../../../core/api/mobile_api.dart';
import '../apparatus_queue_state.dart';
import '../order_card_tone.dart';

OrderCardTone resolveWorkerOrderCardTone({
  required AdminQueueWorkActivity? workActivity,
  required String workerRole,
  required String workerRef,
  AdminProductionOrderStatusDetail? orderStatus,
  AdminOrderControlState orderControl = AdminOrderControlState.active,
  ApparatusQueueOrderState? apparatusState,
  bool printPreflightPassed = false,
}) {
  // The worker queue describes the selected apparatus, including work left by
  // the previous shift. Session ownership does not change the machine status.
  return resolveApparatusOrderCardTone(
    orderStatus: orderStatus,
    orderControl: orderControl,
    apparatusState: apparatusState ?? ApparatusQueueOrderState.pending,
    printPreflightPassed: printPreflightPassed,
  );
}
