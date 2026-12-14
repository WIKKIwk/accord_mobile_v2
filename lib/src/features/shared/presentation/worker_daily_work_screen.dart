import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/urdu_aware_text.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/production/production_day.dart';
import '../../../core/production/roll_weight_validation.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/cards/summary_card.dart';
import '../../../core/widgets/display/app_status_chip.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../../../core/widgets/display/labeled_metric.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../preparation/models/preparation_cutting_work.dart';
import '../../preparation/models/preparation_models.dart';
import '../../raw_material_split/logic/history_labels.dart';
import '../../raw_material_split/models/raw_material_split_models.dart';
import '../../raw_material_split/presentation/raw_material_split_navigation.dart';
import '../../raw_material_split/presentation/raw_material_split_result_view.dart';
import '../../preparation/presentation/preparation_cutting_job_sheet.dart';
import '../../preparation/presentation/preparation_navigation.dart';
import '../../preparation/presentation/widgets/preparation_cutting_order_summary.dart';
import '../../production/data/wip_qr_reprint.dart';
import '../logic/worker_daily_work.dart';
import '../models/app_models.dart';
import 'progress_printer_picker.dart';
import 'widgets/missing_wip_qr_dialog.dart';

part 'worker_daily_work_screen_date_picker.dart';
part 'worker_daily_work_screen_state.dart';
part 'worker_daily_work_screen_groups.dart';
part 'worker_daily_work_screen_wip.dart';
part 'worker_daily_work_screen_edit.dart';
part 'worker_daily_work_screen_details.dart';

typedef WorkerDailyWorkHistoryLoader = Future<List<AdminProgressBatch>>
    Function();

typedef WorkerDailyWorkApparatusLoader = Future<List<AdminApparatus>>
    Function();

typedef WorkerDailyWorkCorrectionSaver = Future<AdminProgressBatch> Function(
  AdminProgressBatchCorrectionInput input,
);

class WorkerDailyWorkScreen extends StatefulWidget {
  const WorkerDailyWorkScreen({
    super.key,
    this.historyLoader,
    this.apparatusLoader,
    this.correctionSaver,
    this.initialDate,
  });

  final WorkerDailyWorkHistoryLoader? historyLoader;
  final WorkerDailyWorkApparatusLoader? apparatusLoader;
  final WorkerDailyWorkCorrectionSaver? correctionSaver;
  final DateTime? initialDate;

  @override
  State<WorkerDailyWorkScreen> createState() => _WorkerDailyWorkScreenState();
}
