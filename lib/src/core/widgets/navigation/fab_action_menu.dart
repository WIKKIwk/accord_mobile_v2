import 'dart:async';
import 'dart:math' as math;

import '../../localization/app_localizations.dart';
import '../../theme/app_theme.dart';
import 'app_navigation_bar.dart';
import 'dock_gesture_overlay.dart';
import 'dock_system_bottom_inset.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/material.dart';
import 'fab/menu_action.dart';

export 'fab/menu_action.dart';

part 'fab/dock_action_menu.dart';
part 'fab/dock_action_overlay.dart';
part 'fab/fab_overlay_action_menu.dart';
part 'fab/action_overlay.dart';
part 'fab/inline_action_menu.dart';
part 'fab/menu_buttons.dart';

final ValueNotifier<bool> dockActionMenuOpen = ValueNotifier<bool>(false);
const double _fabMenuItemHeight = 56.0;
const double _fabActionPaddingStart = 14.0;
const double _fabActionPaddingEnd = 14.0;
const double _fabActionIconGap = 10.0;

OverlayEntry? _dockMenuOverlayEntry;
final GlobalKey<_DockActionOverlayState> _dockMenuOverlayKey =
    GlobalKey<_DockActionOverlayState>();
