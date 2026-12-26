import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../shared/models/app_models.dart';
import '../qolip_search_matcher.dart';
import 'qolip_checkout_return.dart';
import 'widgets/qolip_dock.dart';
import 'widgets/qolip_navigation_drawer.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'qolip_checkouts_screen_models_part_01.dart';
part 'qolip_checkouts_screen_widgets_part_02.dart';
