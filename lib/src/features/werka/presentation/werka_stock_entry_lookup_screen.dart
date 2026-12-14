import 'dart:async';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/customer/customer_priority.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/hub/refresh_hub.dart';
import '../../../core/notifications/store/werka_runtime_store.dart';
import '../../../core/search/search_activity_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/display/app_info_row.dart';
import '../../../core/widgets/display/app_metric_tile.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import '../../shared/models/stock_entry_lookup.dart';
import '../../shared/presentation/scanned_preparation_roll_notes.dart';
import 'widgets/stock_lookup_actions.dart';
import 'werka_success_screen.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'werka_stock_entry_lookup_screen_models_part_01.dart';
part 'werka_stock_entry_lookup_screen_widgets_part_02.dart';
part 'werka_stock_entry_lookup_screen_models_part_03.dart';
