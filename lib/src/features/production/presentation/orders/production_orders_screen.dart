import '../../../../core/widgets/navigation/native_back_button.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' show min, max, Random;
import 'package:crypto/crypto.dart' show sha256;

import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/widgets/display/labeled_metric.dart';
import '../../../../core/widgets/display/detail_info_row.dart';
import '../../../../core/widgets/display/icon_detail_section.dart';
import '../widgets/rezka_order_option_switches.dart';
import '../calculator/order_calculator_screen.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/network/live_reconnect_delay.dart';
import '../../../../core/realtime/worker_live_connection.dart';
import '../../../material_link/presentation/material_link_request_panel.dart';
import '../../../material_link/presentation/worker_material_use_panel.dart';
import '../../../material_link/presentation/layer_roll_journal.dart';
import '../../../../core/production/active_rezka_paddon_store.dart';
import '../../../../core/production/production_data_revision.dart';
import '../../../../core/production/roll_weight_validation.dart';
import '../../../../core/production/rezka_output_deviation.dart';
import '../../../../core/production/rezka_print_queue.dart';
import '../../../../core/production/worker_queue_limit_store.dart';
import '../../../../core/production/worker_queue_warm_store.dart';
import '../../../../core/production/supply_tasks_warm_store.dart';
import '../../../../core/production/preparation_orders_warm_store.dart';
import '../widgets/work_status_actions.dart';
import '../widgets/worker_queue_limit_filter.dart';
import '../widgets/worker_queue_list.dart';
import '../widgets/production_queue_page.dart';
import '../../../../core/formatters/date_time_formatters.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/native_bluetooth_printer.dart';
import '../../../../core/native_usb_printer.dart';
import '../../../../core/print_service.dart';
import '../../../../core/print_transport.dart';
import '../../../../core/session/state/app_session.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../shared/presentation/scanned_preparation_roll_notes.dart';
import '../../../../core/test_mode/test_mode_controller.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/buttons/switcher_add_button.dart';
import '../../../../core/widgets/forms/forms.dart';
import '../../../../core/widgets/feedback/app_dialog_action_row.dart';
import '../../../../core/widgets/feedback/detail_sheet.dart';
import '../../../preparation/presentation/widgets/preparation_cut_layout.dart';
import '../../../../core/widgets/feedback/inline_error_message.dart';
import '../../../../core/widgets/feedback/inline_loading_indicator.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../../core/widgets/feedback/worker_corrections.dart';
import '../../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../../core/widgets/forms/worker_rezka_fields.dart';
import '../../../../core/widgets/lists/expandable_section_header.dart';
import '../../../../core/widgets/lists/expandable_summary_card.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/lists/m3_sequence_list.dart';
import '../../../../core/widgets/transfer/work_map_apparatus_picker.dart';
import '../../../../core/widgets/transfer/work_map_transfer_page.dart';
import '../../../../core/widgets/transfer/transfer_list.dart';
import '../../../../core/widgets/display/app_status_chip.dart';
import '../../../../core/widgets/display/app_info_row.dart';
import '../../../../core/widgets/display/image_fade.dart';
import '../../../../core/widgets/display/order_image_provider.dart';
import '../../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../../aparatchi/presentation/widgets/order_alert_button.dart';
import '../../../aparatchi/presentation/widgets/active_rezka_paddon_action.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../../boyoqchi/models/returned_paint_models.dart';
import '../../../boyoqchi/presentation/widgets/returned_paint_sheet.dart';
import '../../../boyoqchi/state/returned_paint_draft_store.dart';
import '../../../material_taminotchi/presentation/widgets/material_taminotchi_dock.dart';
import '../../../gscale/presentation/gscale_mode_screen.dart';
import '../../../material_taminotchi/presentation/widgets/material_taminotchi_navigation_drawer.dart';
import '../../../qolip/presentation/qolip_home_screen.dart'
    show
        showQolipProductSpecSheet,
        showQolipPrinterPicker,
        qolipPrinterChoiceForDriver;
import '../../../preparation/models/preparation_models.dart';
import '../../../preparation/logic/preparation_cutting.dart';
import '../../../preparation/presentation/widgets/preparation_cutting_formula_picker.dart';
import '../../../preparation/presentation/widgets/preparation_cutting_order_summary.dart';
import '../../../preparation/presentation/widgets/preparation_cutting_warehouse_picker.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../preparation/presentation/preparation_navigation.dart';
import '../../../preparation/presentation/preparation_order_formula_screen.dart';
import '../../../preparation/presentation/preparation_formula_variants_screen.dart';
import '../../../qolip/presentation/widgets/qolip_dock.dart';
import '../../../qolip/state/qolip_data_revision.dart';
import '../../../waste/presentation/waste_operator_screen.dart';
import '../../../qolip/presentation/widgets/qolip_navigation_drawer.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../logic/apparatus_queue_state.dart';
import '../../logic/factory_map_status.dart';
import '../../logic/production_map_wip_facts.dart';
import '../../logic/canonical_apparatus_display.dart';
import '../../logic/production_map_edit_policy.dart';
import '../../data/production_orders_repository.dart';
import '../../logic/order_card_tone.dart';
import '../../logic/worker/order_card_tone.dart';
import '../../logic/order_identity.dart';
import '../../logic/order_lifecycle.dart';
import '../../logic/order_sync.dart';
import '../../logic/order_search.dart';
import '../../logic/worker/apparatus_tabs.dart';
import '../../logic/worker/completed_orders.dart';
import '../../data/production_order_metrics.dart';
import '../../logic/order_calculation.dart';
import '../../logic/production_map_chain.dart';
import '../../logic/production_orders_workspace.dart';
import '../../logic/production_map_pechat_rules.dart';
import '../../models/production_map_models.dart';
import '../../state/calculate_order_store.dart';
import '../../../shared/presentation/widgets/wip_status_chip.dart';
import '../../../shared/presentation/widgets/worker_wip_details.dart';
import '../../../shared/presentation/widgets/worker_output_history.dart';
import '../../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import '../../state/sequence_apparatus_store.dart';
import '../../state/order_page_cache.dart';
import '../../state/sequence_warm_store.dart';
import '../../../../core/cache/production_snapshot_store.dart';
import '../../../../core/widgets/display/production_combo_summary.dart';
import '../../../../core/cache/production_snapshot_models.dart';
import '../../../shared/models/wip_batch_status.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/order_image_viewer.dart';
import '../../../../core/scanner/raw_material_barcode.dart';
import '../../../../core/widgets/scanner/production_quick_scanner_panel.dart';
import '../../models/production_map_editor_args.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';
import '../widgets/order_document_number_dialog.dart';
import '../widgets/order_document_number_label.dart';
import '../widgets/production_orders_tab_bar.dart';
import '../widgets/production_sequence_row.dart';
import '../../../shared/presentation/widgets/user_directory_list.dart';
import '../../../../core/widgets/forms/app_search_field.dart';
import '../../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../../core/navigation/drawer_navigation.dart';
import '../../../../core/widgets/filters/expandable_filter_chip.dart';
import '../widgets/sequence_apparatus_filter.dart';
import '../../../../core/widgets/feedback/top_notice.dart';
import '../widgets/opened_order_edit_error_dialog.dart';
import '../../../../core/printing/progress_printer_option.dart';
import '../../../shared/presentation/progress_printer_picker.dart';
import '../widgets/opened_order_list.dart';
import '../widgets/order_card_colors.dart';
import '../widgets/order_titles.dart';
import '../widgets/production_order_cover_image.dart';
import '../widgets/pending_order_widgets.dart';

import '../../models/progress_qr_scan_args.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/localization/urdu_aware_text.dart';

part 'wip/wip_scan.dart';
part 'order_helpers.dart';
part 'detail/detail_widgets.dart';
part 'summary_details.dart';
part 'detail/read_only_sheet.dart';
part 'supply/material_delivery.dart';
part 'worker/scan_bootstrap.dart';
part 'worker/automatic_qolips.dart';
part 'detail/detail_sync.dart';
part 'sync/live_state.dart';
part 'management/order_paging.dart';
part 'management/order_detail.dart';
part 'management/orders_detail.dart';
part 'rezka/rezka_orders_page.dart';
part 'management/order_detail_host.dart';
part 'management/order_detail_preview.dart';
part 'sync/page_cache.dart';
part 'sync/warm_state.dart';
part 'sync/snapshot_cache.dart';
part 'management/live_orders.dart';
part 'transfer/move_state.dart';
part 'detail/detail_material_widgets.dart';
part 'detail/detail_map_widgets.dart';
part 'detail/stage_participants.dart';
part 'transfer/move_widgets.dart';
part 'management/closed_widgets.dart';
part 'management/closed_log_sheet.dart';
part 'management/completion_widgets.dart';
part 'sequence/sequence_widgets.dart';
part 'sequence/sequence_assignment_sheet.dart';
part 'sequence/sequence_qolip_sheet.dart';
part 'supply/qolip_tasks.dart';
part 'supply/supply_tasks.dart';
part 'supply/material_returns.dart';
part 'preparation/preparation_list.dart';
part 'preparation/preparation_cutting.dart';
part 'preparation/manual_cut_panel.dart';
part 'preparation/manual_cut_details.dart';
part 'preparation/cut_metres_sheet.dart';
part 'preparation/hadavoy_sheet.dart';
part 'transfer/move_module.dart';
part 'worker/progress_qty.dart';
part 'module_pages.dart';
part 'worker/layer_remainders.dart';
part 'wip/wip_history_sheet.dart';
part 'wip/scanned_wip.dart';
part 'order_view_models.dart';
part 'detail/read_only_helpers.dart';
part 'transfer/move_helpers.dart';
part 'queue_helpers.dart';
part 'worker/queue_window.dart';
part 'worker/queue_list.dart';
part 'worker/order_presentation.dart';
part 'worker/qr_context.dart';
part 'apparatus_helpers.dart';
part 'rezka/rezka_frame_print.dart';
part 'rezka/rezka_deviation.dart';
part 'production_orders_state.dart';
part 'worker/re_pause.dart';
part 'worker/temporary_pause.dart';
part 'worker/cancel_start.dart';
part 'worker/print_preflight_reopen.dart';
part 'worker/reactivation.dart';
part 'worker/reactivation_reclose.dart';
part 'production_orders_widgets.dart';
part 'detail/start_card.dart';
part 'worker/output_progress.dart';

const double _openedOrderPanelCardGap = 4;
const double _openedOrderPanelTopGap = 8;
const ShapeBorder _orderDetailSheetShape = workerOrderDetailSheetShape;

/// Report-specific controls around the work map's existing Orders module.
typedef ProductionOrderReport = ({
  Widget filterSliver,
  Set<String>? matchingIds,
  Set<String> selectedIds,
  ValueChanged<String> toggle,
  Future<void> Function() refresh,
  ScrollController scroll,
});

class ProductionOrdersScreen extends StatefulWidget {
  const ProductionOrdersScreen({
    super.key,
    this.report,
    this.readOnly = false,
    this.workerMode = false,
    this.initialWorkerQrPayload = '',
    this.supplyViewerMode = false,
    this.qolipTasksMode = false,
    this.materialTasksMode = false,
    this.progressDriverUrlPicker,
    this.closedOrdersLoader,
    this.completionRequestsLoader,
    this.queueSnapshotLoader,
    this.apparatusLoader,
    this.liveEventsLoader,
    this.notificationEventsLoader,
    this.orderPageLoader,
    this.orderDetailLoader,
    this.sequenceWarmStore,
    this.supplyTaskWindowLoader,
    this.supplyTaskEventsLoader,
    this.supplyOrderDetailLoader,
  }) : assert(!(workerMode && supplyViewerMode));

  const ProductionOrdersScreen.workerQueue({
    Key? key,
    String initialWorkerQrPayload = '',
  }) : this(
          key: key,
          readOnly: true,
          workerMode: true,
          initialWorkerQrPayload: initialWorkerQrPayload,
        );

  const ProductionOrdersScreen.supplySequence({Key? key})
      : this(key: key, readOnly: true, supplyViewerMode: true);

  const ProductionOrdersScreen.qolipTasks({Key? key})
      : this(
          key: key,
          readOnly: true,
          supplyViewerMode: true,
          qolipTasksMode: true,
        );

  const ProductionOrdersScreen.materialTasks({Key? key})
      : this(
          key: key,
          readOnly: true,
          supplyViewerMode: true,
          materialTasksMode: true,
        );

  final ProductionOrderReport? report;
  final bool readOnly;
  final bool workerMode;
  final String initialWorkerQrPayload;
  final bool supplyViewerMode;
  final bool qolipTasksMode;
  final bool materialTasksMode;
  final Future<String?> Function(BuildContext context)? progressDriverUrlPicker;
  final Future<List<AdminClosedProductionOrder>> Function()? closedOrdersLoader;
  final Future<List<AdminCompletionRequestNotification>> Function()?
      completionRequestsLoader;
  final Future<AdminApparatusQueueSnapshot> Function()? queueSnapshotLoader;
  final Future<List<AdminApparatus>> Function()? apparatusLoader;
  final Stream<Object> Function()? liveEventsLoader;
  final Stream<List<AdminCompletionRequestNotification>> Function()? notificationEventsLoader;
  final AdminProductionOrderPageLoader? orderPageLoader;
  final Future<AdminApparatusQueueSnapshot> Function({
    required String apparatus,
    required String orderId,
  })? orderDetailLoader;
  final ProductionSequenceWarmStore? sequenceWarmStore;
  final SupplyTaskWindowLoader? supplyTaskWindowLoader;
  final SupplyTaskEventsLoader? supplyTaskEventsLoader;
  final Future<ProductionMapSaved> Function(String)? supplyOrderDetailLoader;

  @override
  // Task routes must not initialize the global production stream/state.
  // ignore: no_logic_in_create_state
  State<ProductionOrdersScreen> createState() {
    final workspace = productionOrdersWorkspace(
      role: AppSession.instance.operationalProfile?.role,
      testMode: AppSession.instance.isTestModeSession,
      supplyViewer: supplyViewerMode,
      taskList: qolipTasksMode || materialTasksMode,
      hasQueueLoader: queueSnapshotLoader != null,
      hasTaskLoader: supplyTaskWindowLoader != null,
    );
    return switch (workspace) {
      ProductionOrdersWorkspace.preparation => _PreparationOrdersListState(),
      ProductionOrdersWorkspace.supplyTasks => _SupplyTasksScreenState(),
      ProductionOrdersWorkspace.orders => _ProductionOrdersScreenState(),
    };
  }
}
