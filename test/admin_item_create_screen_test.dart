import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_loading_indicator.dart';
import 'package:accord_mobile_v2/src/features/catalog/logic/item_groups.dart';
import 'package:accord_mobile_v2/src/features/catalog/models/item_group_tree_entry.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/calculator/order_calculator_screen.dart';
import 'package:accord_mobile_v2/src/features/catalog/presentation/item_catalog_screen.dart';
import 'package:accord_mobile_v2/src/features/catalog/presentation/widgets/item_catalog_list.dart';
import 'package:accord_mobile_v2/src/features/catalog/state/item_catalog_cache.dart';
import 'package:accord_mobile_v2/src/core/widgets/forms/app_search_field.dart';
import 'package:accord_mobile_v2/src/core/widgets/filters/expandable_filter_chip.dart';
import 'package:accord_mobile_v2/src/core/widgets/cards/summary_card.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'admin_item_create_screen_test_widgets_part_01.dart';
part 'sales_manager_item_create_test_part.dart';
part 'admin_item_create_screen_test_declarations_part_02.dart';
part 'admin_item_create_screen_test_cases_resplit_part_01.dart';
part 'admin_item_create_screen_test_cases_resplit_part_02.dart';
part 'admin_item_create_screen_test_group_filter_part.dart';
part 'admin_item_create_screen_test_selection_part.dart';
part 'admin_item_create_screen_test_auto_code_part.dart';
part 'admin_item_create_order_return_test_part.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
  });

  setUp(() {
    ItemCatalogCache.instance.clear();
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'ADMIN-001',
      phone: '',
      avatarUrl: '',
      capabilities: [
        'admin.access',
        'catalog.item.read',
        'catalog.item.create'
      ],
    );
  });

  tearDown(() {
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  _registerSalesManagerItemCreateTests();
  _registerAdminItemCreateScreenCases01();

  _registerAdminItemCreateScreenCases02();
  _registerAdminItemGroupFilterTests();
  _registerAdminItemSelectionTests();
  _registerAdminItemAutoCodeTests();
  _registerAdminItemOrderReturnTests();
}
