import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/display/motion_widgets.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart' show AppRefreshIndicator;
import '../../directory/logic/role_assignments.dart';
import '../../production/logic/canonical_apparatus_display.dart';
import '../../shared/models/app_models.dart';
import '../../directory/presentation/widgets/apparatus_scope_picker.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../management/presentation/widgets/management_shell.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'admin_roles_screen_widgets_part_01.dart';
part 'admin_roles_screen_widgets_part_02.dart';
part 'admin_roles_screen_models_part_03.dart';
part 'admin_roles_screen_helpers_part_04.dart';

const double _adminRolesPanelGap = 4;
