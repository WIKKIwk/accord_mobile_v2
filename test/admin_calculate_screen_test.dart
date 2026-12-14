import 'dart:convert';
import 'dart:async';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/calculator/order_calculator_screen.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/features/production/logic/production_map_eligibility.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_editor_args.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:accord_mobile_v2/src/features/production/state/calculate_order_store.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'admin_calculate_screen_test_widgets_part_01.dart';
part 'admin_calculate_screen_test_cases_resplit_part_01.dart';
part 'admin_calculate_screen_test_cases_resplit_part_02.dart';
part 'admin_calculate_screen_print_val_tests.dart';
part 'admin_calculate_screen_products_tests.dart';
part 'admin_calculate_screen_combo_tests.dart';
part 'admin_calculate_screen_flexo_tests.dart';
part 'admin_calculate_screen_waste_tests.dart';
part 'admin_calculate_screen_pending_order_tests.dart';
part 'admin_calculate_screen_order_edit_tests.dart';
part 'admin_calculate_screen_quick_order_http_tests.dart';
part 'linked_template_regression_test_part.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(const <String, Object>{});
    resetMobileApiTestModeData();
    await CalculateOrderTemplateStore.instance.debugReset();
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'ADMIN-001',
      phone: '',
      avatarUrl: '',
    );
  });

  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  _registerAdminCalculateScreenCases01();

  _registerAdminCalculateScreenCases02();
  _registerPrintValTests();
  _registerProductTests();
  _registerComboTests();
  _registerFlexoTests();
  _registerWasteTests();
  _registerPendingOrderTests();
  _registerOpenedOrderEditTests();
  _registerQuickOrderHttpTests();
  _registerLinkedTemplateRegressionTests();
}
