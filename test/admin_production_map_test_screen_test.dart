import 'dart:async';
import 'dart:convert';
import 'order_image_test_data.dart';
import 'production_snapshot_test_backend.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'order_scan_bootstrap_fixtures.dart';
import 'support/admin_order_page_window.dart';
import 'support/order_detail_queue_fixture.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_cache.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_disk_store_stub.dart';

import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/production/production_data_revision.dart';
import 'package:accord_mobile_v2/src/core/widgets/transfer/two_pane_transfer.dart';
import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/native_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/core/printing/session_bluetooth_printer.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_pechat_rules.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_edit_policy.dart';
import 'package:accord_mobile_v2/src/features/production/logic/canonical_apparatus_groups.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/order_image_thumb.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/top_notice.dart';
import 'package:accord_mobile_v2/src/features/production/state/calculate_order_store.dart';
import 'package:accord_mobile_v2/src/features/production/state/sequence_apparatus_store.dart';
import 'package:accord_mobile_v2/src/features/production/state/order_page_cache.dart';
import 'package:accord_mobile_v2/src/features/production/state/sequence_warm_store.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_eligibility.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_order_flow.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_editor_args.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/map_editor/production_map_editor_screen.dart';
import 'package:accord_mobile_v2/src/core/widgets/scanner/production_quick_scanner_panel.dart';
import 'package:accord_mobile_v2/src/core/widgets/scanner/raw_material_scan_dialog.dart';
import 'package:accord_mobile_v2/src/features/aparatchi/presentation/widgets/aparatchi_dock.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/models/inventory_movement_models.dart';
import 'package:accord_mobile_v2/src/features/boyoqchi/state/returned_paint_draft_store.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

part 'admin_production_map_test_screen_test_helpers_part_01.dart';
part 'admin_production_map_warm_navigation_test_part.dart';
part 'admin_production_map_test_screen_test_helpers_part_02.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_01.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_02.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_03.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_04.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_05.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_06.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_07.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_08.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_09.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_10.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_11.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_12.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_13.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_14.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_15.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_16.dart';
part 'admin_production_map_rezka_astatka_test_part.dart';
part 'admin_production_map_rezka_astatka_safety_test_part.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_17.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_18.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_19.dart';
part 'admin_production_map_rezka_wip_completion_waste_test_part.dart';
part 'admin_production_map_rezka_recorded_rolls_test_part.dart';
part 'admin_production_map_rezka_print_optimization_test_part.dart';
part 'admin_production_map_rezka_deviation_warning_test_part.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_20.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_21.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_22.dart';
part 'admin_production_map_test_screen_test_cases_resplit_part_23.dart';
part 'admin_production_map_worker_latency_test_part.dart';
part 'admin_production_map_worker_notices_test_part.dart';
part 'admin_production_map_worker_material_width_notice_test_part.dart';
part 'admin_production_map_worker_material_presentation_test_part.dart';
part 'admin_production_map_worker_fab_qr_test_part.dart';
part 'admin_production_map_worker_tab_qr_test_part.dart';
part 'admin_production_map_worker_qr_window_test_part.dart';
part 'admin_production_map_worker_compact_qr_test_part.dart';
part 'admin_production_map_worker_fab_latency_test_part.dart';
part 'admin_production_map_inline_wip_guidance_test_part.dart';
part 'admin_production_map_worker_qr_errors_test_part.dart';
part 'admin_production_map_frozen_visibility_test_part.dart';
part 'admin_production_map_stage_freeze_test_part.dart';
part 'admin_production_map_wip_route_continuity_test_part.dart';
part 'admin_production_map_mixed_wip_test_part.dart';
part 'admin_production_map_worker_recovery_test_part.dart';
part 'admin_production_map_worker_activity_test_part.dart';
part 'admin_production_map_worker_queue_ordering_test_part.dart';
part 'admin_production_map_rezka_frame_only_test_part.dart';
part 'admin_production_map_alternative_visibility_test_part.dart';
part 'admin_production_map_repeated_stage_tone_test_part.dart';
part 'admin_production_map_print_method_tests.dart';
part 'admin_production_map_order_image_zoom_test_part.dart';
part 'admin_production_map_worker_wip_accuracy_test_part.dart';
part 'admin_production_map_worker_completed_wip_test_part.dart';
part 'admin_production_map_worker_map_wip_test_part.dart';
part 'admin_production_map_worker_output_progress_test_part.dart';
part 'admin_production_map_wip_facts_test_part.dart';
part 'admin_production_map_stage_participants_test_part.dart';
part 'admin_production_map_admin_status_scope_test_part.dart';
part 'admin_production_map_merge_confirmation_test_part.dart';
part 'admin_production_map_sequence_reorder_test_part.dart';
part 'sales_manager_work_map_test_part.dart';
part 'admin_production_map_admin_paging_test_part.dart';
part 'admin_production_map_early_close_test_part.dart';
part 'admin_production_map_order_delete_test_part.dart';
part 'admin_production_map_closed_sync_test_part.dart';
part 'admin_production_map_order_alert_test_part.dart';
part 'admin_production_map_scan_bootstrap_test_part.dart';
part 'admin_production_map_qolip_automatic_test_part.dart';
part 'admin_production_map_worker_sync_optimization_test_part.dart';
part 'admin_production_map_stream_efficiency_test_part.dart';
part 'admin_production_map_page_stream_races_test_part.dart';
part 'admin_production_map_connection_indicator_test_part.dart';
part 'admin_production_map_page_cache_test_part.dart';
part 'admin_production_map_persistent_page_cache_test_part.dart';
part 'admin_production_map_sequence_stream_sync_test_part.dart';
part 'admin_production_map_sequence_positions_test_part.dart';
part 'admin_production_map_material_delivery_test_part.dart';
part 'admin_production_map_lamination_astatka_scope_test_part.dart';
part 'admin_production_map_qolip_alternative_sets_test_part.dart';
part 'admin_production_map_resume_wip_test_part.dart';
part 'admin_production_map_re_pause_test_part.dart';
part 'admin_production_map_cross_role_test_part.dart';
part 'admin_production_map_cancel_start_test_part.dart';
part 'admin_production_map_scanned_wip_test_part.dart';
part 'admin_production_map_temporary_pause_test_part.dart';
part 'admin_production_map_print_preflight_reopen_test_part.dart';
part 'admin_production_map_reactivation_reclose_test_part.dart';
part 'admin_production_map_reactivation_test_part.dart';
part 'admin_production_map_order_summary_test_part.dart';

const _godexId = 'apparatus:test:godex-demo';
const _print7Id = 'apparatus:default:bosma_7';
const _print8Id = 'apparatus:default:bosma_8';
const _print9Id = 'apparatus:default:bosma_9';
const _flexoId = 'apparatus:default:asset-005';
const _lamination1Id = 'apparatus:default:asset-007';
const _lamination2Id = 'apparatus:default:asset-008';
const _coldGlueId = 'apparatus:default:holodniy_kley';
const _extruderId = 'apparatus:default:asset-004';
const _rezkaId = 'apparatus:default:asset-010';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final originalMobileScannerPlatform = MobileScannerPlatform.instance;

  setUpAll(() {
    MobileScannerPlatform.instance = _TestMobileScannerPlatform();
  });

  tearDownAll(() {
    MobileScannerPlatform.instance = originalMobileScannerPlatform;
  });

  setUp(() {
    ProductionOrderPageCache.instance.clear();
    ProductionOrderPageCache.debugOverride = ProductionOrderPageCache();
    ProductionSnapshotStore.debugOverride = ProductionSnapshotStore(
        backend: MemoryProductionSnapshotBackend());
    OrderImageCache.debugOverride = OrderImageCache(disk: createOrderImageDiskStore());
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    resetMobileApiTestModeData();
    SequenceApparatusStore.instance.clearCache();
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'ADMIN-001',
      phone: '',
      avatarUrl: '',
      capabilities: ['admin.access'],
    );
  });

  tearDown(() async {
    ProductionOrderPageCache.instance.clear();
    ProductionOrderPageCache.debugOverride = null;
    ProductionSnapshotStore.debugOverride = null;
    await OrderImageCache.instance.clear();
    OrderImageCache.debugOverride = null;
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
    setMobileApiTestModeForceProductionMapMenuLoadFailure(false);
    setMobileApiTestModeForceProductionMapQueueSnapshotLoadFailure(false);
    setMobileApiTestModeForceCompletedProductionMapOrdersLoadFailure(false);
  });

  _registerAdminProductionMapTestScreenCases01();
  _registerAlternativeVisibilityTests();
  _registerRepeatedStageToneTests();
  _registerAdminStatusScopeTests();
  _registerMergeConfirmationTests();
  _registerSalesManagerWorkMapTests();
  _registerSequenceReorderTests();
  _registerAdminPagingTests();
  _registerEarlyCloseMenuTests();
  _registerOrderDeleteTests();
  _registerClosedOrdersSyncTests();
  _registerOrderAlertTests();
  _registerScanBootstrapTests();
  _registerAutomaticQolipTests();
  _registerAutomaticQolipLiveTests();
  _registerWorkerSyncOptimizationTests();
  _registerStreamEfficiencyTests();
  _registerPageStreamRaceTests();
  _registerConnectionIndicatorTests();
  _registerAdminPageCacheTests();
  _registerAdminWarmNavigationTests();
  _registerAdminPersistentPageCacheTests();
  _registerSequenceStreamSyncTests();
  _registerSequencePositionsTests();
  _registerMaterialDeliveryTests();
  _registerLaminationAstatkaScopeTests();
  _registerQolipAlternativeSetTests();
  _registerResumeWipTests();
  _registerRePauseTests();
  _registerCrossRoleResumeTests();
  _registerCrossRoleStartTests();
  _registerCrossRoleTemporaryTests();
  _registerCrossRoleFinishTests();
  _registerTemporaryPauseTests();
  _registerCancelStartTests();
  _registerScannedWipTests();
  _registerPrintPreflightReopenTests();
  _registerRecloseTests();
  _registerReactivationTests();
  _registerPrintMethodRoutingTests();
  _registerOrderSummaryTests();

  _registerAdminProductionMapTestScreenCases02();

  _registerAdminProductionMapTestScreenCases03();

  _registerAdminProductionMapTestScreenCases04();

  _registerAdminProductionMapTestScreenCases05();

  _registerAdminProductionMapTestScreenCases06();

  _registerAdminProductionMapTestScreenCases07();

  _registerAdminProductionMapTestScreenCases08();

  _registerAdminProductionMapTestScreenCases09();

  _registerAdminProductionMapTestScreenCases10();

  _registerAdminProductionMapTestScreenCases11();

  _registerAdminProductionMapTestScreenCases12();

  _registerAdminProductionMapTestScreenCases13();

  _registerAdminProductionMapTestScreenCases14();

  _registerAdminProductionMapTestScreenCases15();

  _registerAdminProductionMapTestScreenCases16();
  _registerRezkaIntermediateAstatkaTests();
  _registerRezkaAstatkaSafetyTests();

  _registerAdminProductionMapTestScreenCases17();

  _registerAdminProductionMapTestScreenCases18();

  _registerAdminProductionMapTestScreenCases19();
  _registerRezkaWipCompletionWasteTests();
  _registerRezkaRecordedRollTests();
  _registerRezkaPrintOptimizationTests();
  _registerRezkaDeviationWarningTests();

  _registerAdminProductionMapTestScreenCases20();

  _registerAdminProductionMapTestScreenCases21();

  _registerAdminProductionMapTestScreenCases22();

  _registerAdminProductionMapTestScreenCases23();
  _registerWorkerLatencyTests();
  _registerWorkerColourLatencyTests();
  _registerWorkerNoticeTests();
  _registerWorkerMaterialWidthNoticeTests();
  _registerWorkerMaterialPresentationTests();
  _registerWorkerFabQrTests();
  _registerWorkerTabQrTests();
  _registerWorkerQrWindowTests();
  _registerCompactWorkerQrTests();
  _registerWorkerFabLatencyTests();
  _registerInlineWipGuidanceTests();
  _registerWorkerQrErrorTests();
  _registerWipRouteContinuityTests();
  _registerMixedWipTests();
  _registerWorkerRecoveryTests();
  _registerWorkerActivityTests();
  _registerWorkerQueueOrderingTests();
  _registerRezkaFrameOnlyTests();
  _registerOrderImageZoomTests();
  _registerWorkerWipAccuracyTests();
  _registerWorkerCompletedWipTests();
  _registerWorkerMapWipTests();
  _registerWorkerOutputProgressTests();
  _registerFrozenWorkerVisibilityTests();
  _registerStageFreezeScopeTests();
  _registerAdminMapWipFactsTests();
  _registerStageParticipantsTests();
}
