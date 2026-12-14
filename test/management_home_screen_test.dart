import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/theme/app_theme.dart';
import 'package:accord_mobile_v2/src/core/theme/theme_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/motion_widgets.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/management_home_screen.dart';
import 'package:accord_mobile_v2/src/features/management/presentation/widgets/management_navigation_drawer.dart';
import 'package:accord_mobile_v2/src/features/management/state/management_overview_store.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/profile_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'management_home_screen_test_fixtures.dart';
part 'management_home_screen_test_navigation.dart';
part 'management_home_screen_test_localization.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  _registerHomeNavigationTests();

  _registerHomeLocalizationTests();
}
