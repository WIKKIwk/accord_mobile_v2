import 'dart:async';
import 'dart:math' as math;

import '../../localization/app_localizations.dart';
import '../../theme/app_theme.dart';
import 'app_navigation_bar.dart';
import 'dock_gesture_overlay.dart';
import 'dock_system_bottom_inset.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'fab/menu_action.dart';

export 'fab/menu_action.dart';

part 'fab/dock_action_menu.dart';
part 'fab/dock_action_overlay.dart';
part 'fab/fab_overlay_action_menu.dart';
part 'fab/action_overlay.dart';
part 'fab/inline_action_menu.dart';
part 'fab/menu_buttons.dart';
part 'fab/menu_motion.dart';

final ValueNotifier<bool> dockActionMenuOpen = ValueNotifier<bool>(false);
const double _fabClosedSize = 80.0;
const double _fabOpenSize = 56.0;
const double _menuItemGap = 4.0;
const double _groupButtonGap = 10.0;
const double _menuTrailingInset = 16.0;
const double _stackTrailingInset = 16.0;
const double _fabMenuItemHeight = 56.0;
const double _fabActionPaddingStart = 14.0;
const double _fabActionPaddingEnd = 14.0;
const double _fabActionIconGap = 10.0;

OverlayEntry? _dockMenuOverlayEntry;
final GlobalKey<_DockActionOverlayState> _dockMenuOverlayKey =
    GlobalKey<_DockActionOverlayState>();
