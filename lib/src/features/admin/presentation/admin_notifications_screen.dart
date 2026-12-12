import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../production/presentation/orders/production_orders_screen.dart' show productionMapLiveReconnectDelay;
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../shared/models/app_models.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import 'widgets/admin_dock.dart';
import 'widgets/admin_drawer_navigation.dart';
import 'widgets/admin_navigation_drawer.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import '../../../core/widgets/shell/app_shell.dart';

part 'admin_notifications_screen_widgets_part_01.dart';
part 'admin_notifications_screen_declarations_part_02.dart';
