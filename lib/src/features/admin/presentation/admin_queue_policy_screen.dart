import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';

part 'admin_queue_policy_screen_widgets_part_01.dart';
part 'admin_queue_policy_screen_declarations_part_02.dart';

const double _queuePolicyPanelGap = 4;
const double _queuePolicyPanelTopGap = 4;
