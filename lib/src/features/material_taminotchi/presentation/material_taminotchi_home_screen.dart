import 'dart:async';

import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/app_sheet_handle.dart';
import '../../../core/widgets/lists/history_states.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../../../core/widgets/display/motion_widgets.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../raw_materials/models/raw_material_assignment_args.dart';
import '../../../core/scanner/raw_material_barcode.dart';
import '../../../core/widgets/scanner/raw_material_scan_dialog.dart';
import '../../shared/models/app_models.dart';
import 'widgets/material_taminotchi_dock.dart';
import 'widgets/material_taminotchi_navigation_drawer.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'material_taminotchi_home_screen_widgets_part_01.dart';
part 'material_taminotchi_home_screen_declarations_part_02.dart';
part 'material_taminotchi_home_screen_declarations_part_03.dart';
