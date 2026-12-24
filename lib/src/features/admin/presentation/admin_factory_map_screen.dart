import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../shared/models/app_models.dart';
import '../../production/logic/apparatus_queue_state.dart';
import '../logic/factory_map_bindings.dart';
import '../logic/factory_map_live.dart';
import '../../production/logic/factory_map_status.dart';
import '../logic/factory_map_stock.dart';
import '../logic/factory_map_mapping.dart';
import '../logic/factory_map_order_filter.dart';
import '../../production/models/production_map_models.dart';
import 'admin_factory_map_viewer.dart';
import '../../production/presentation/orders/production_orders_screen.dart'
    show showAdminProductionMapOrderReadOnlyDetail;
import '../../management/presentation/widgets/management_dock.dart';
import '../../../core/widgets/filters/expandable_filter_chip.dart';
import '../../management/presentation/widgets/management_shell.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import 'widgets/factory_map_unlink_dialog.dart';
import '../../../core/session/session.dart';

part 'admin_factory_map_screen_helpers_part_01.dart';
part 'admin_factory_map_screen_models_part_02.dart';
part 'admin_factory_map_screen_models_part_03.dart';
