import 'dart:async';

import '../logic/paint_request_labels.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/action_message.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import '../../shared/models/app_models.dart';
import '../models/returned_paint_models.dart';
import 'widgets/paint_request_card.dart';
import 'widgets/boyoqchi_dock.dart';
import 'widgets/boyoqchi_navigation_drawer.dart';
import 'package:flutter/material.dart';

part 'boyoqchi_home_screen_widgets_part_01.dart';
part 'boyoqchi_home_screen_helpers_part_02.dart';
