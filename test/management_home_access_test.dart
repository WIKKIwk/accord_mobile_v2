import 'package:accord_mobile_v2/src/app/app_routes.dart';
import 'package:accord_mobile_v2/src/features/management/logic/management_home_access.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ManagementHomeAccess access(
    UserRole? role, {
    bool allowed = true,
    Set<String> capabilities = const {},
  }) =>
      ManagementHomeAccess(
        role: role,
        hasCapability: capabilities.contains,
        canOpenRoute: (_) => allowed,
      );

  test('denied destinations stay hidden for every role', () {
    for (final role in [null, ...UserRole.values]) {
      final home = access(role, allowed: false);
      expect(home.showsAction(AppRoutes.adminItemBulkMove), isFalse);
      expect(home.canOpenRoute(AppRoutes.adminFactoryMap), isFalse);
    }
  });

  test('sales menu keeps extra restrictions even with expanded grants', () {
    final sales = access(UserRole.salesManager);
    for (final route in [
      AppRoutes.adminItemCreate,
      AppRoutes.adminUserCreate,
      AppRoutes.adminSuppliers,
      AppRoutes.adminProductionMapTest,
    ]) {
      expect(sales.showsAction(route), isFalse);
      expect(access(UserRole.admin).showsAction(route), isTrue);
      expect(access(UserRole.brigader).showsAction(route), isTrue);
    }
    expect(sales.showsAction(AppRoutes.adminItemBulkMove), isTrue);
    expect(sales.showActionIcons, isFalse);
    expect(access(UserRole.brigader).showActionIcons, isTrue);
  });

  test('summary depends on the supplier read grant, independent of role', () {
    for (final role in UserRole.values) {
      expect(access(role).canLoadSummary, isFalse);
      expect(
        access(role, capabilities: {'party.supplier.read'}).canLoadSummary,
        isTrue,
      );
    }
  });
}
