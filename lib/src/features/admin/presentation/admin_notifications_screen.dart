import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/network/live_reconnect_delay.dart';
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../shared/models/app_models.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import '../../../core/widgets/shell/app_shell.dart';

part 'admin_notifications_screen_widgets_part_01.dart';
part 'admin_notifications_screen_declarations_part_02.dart';
