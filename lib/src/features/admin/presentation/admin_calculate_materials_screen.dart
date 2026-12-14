import '../../shared/presentation/widgets/material_variant_fields.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms/forms.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/lists/m3_sequence_list.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../management/presentation/widgets/management_navigation_drawer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

part 'admin_calculate_materials_screen_widgets_part_01.dart';
part 'admin_calculate_materials_screen_widgets_part_02.dart';

final _decimalFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'));
