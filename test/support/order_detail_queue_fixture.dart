import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';

AdminApparatusQueueOrderActionControl freshStartQueueControl({
  bool materialScanRequired = false,
  AdminQueueQolipMode qolipMode = AdminQueueQolipMode.notRequired,
}) {
  return AdminApparatusQueueOrderActionControl(
    state: 'pending',
    allowedActions: const {'start'},
    hasOnlyKnownActions: true,
    interaction: AdminQueueWorkerInteraction(
      mode: AdminQueueInteractionMode.freshStart,
      startMaterialsMode: materialScanRequired
          ? AdminQueueStartMaterialsMode.scanRequired
          : AdminQueueStartMaterialsMode.hidden,
      materialScanRequired: materialScanRequired,
      assignedMaterialsDisplayOnly: true,
      materialIntakeAllowed: false,
      previousWipMode: AdminQueuePreviousWipMode.notRequired,
      qolipMode: qolipMode,
    ),
  );
}

// Detail refreshes read the test API even when the list used a local snapshot.
AdminApparatusQueueOrderActionControl setOrderDetailQueueFixture(
  String apparatus,
  String orderId, {
  bool paused = false,
}) {
  final control = paused
      ? const AdminApparatusQueueOrderActionControl(
          state: 'paused',
          allowedActions: {'resume'},
          hasOnlyKnownActions: true,
          interaction: AdminQueueWorkerInteraction(
            mode: AdminQueueInteractionMode.paused,
            startMaterialsMode: AdminQueueStartMaterialsMode.hidden,
            materialScanRequired: false,
            assignedMaterialsDisplayOnly: true,
            materialIntakeAllowed: false,
            previousWipMode: AdminQueuePreviousWipMode.notRequired,
            qolipMode: AdminQueueQolipMode.notRequired,
          ),
        )
      : freshStartQueueControl();
  setMobileApiTestModeQueueActionControlFixture(
    apparatus: apparatus,
    orderId: orderId,
    control: control,
  );
  return control;
}
