import 'package:accord_mobile_v2/src/features/catalog/logic/catalog_access.dart';
import 'package:accord_mobile_v2/src/features/catalog/logic/item_creation.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sales = CatalogAccess(UserRole.salesManager);
  const admin = CatalogAccess(UserRole.admin);
  test(
      'sales managers see finished goods and cannot bulk move with a stale grant',
      () {
    expect(sales.finishedGoodsOnly, isTrue);
    expect(sales.includeImages, isFalse);
    expect(sales.canSelect(selectionEnabled: true, canBulkMove: true), isFalse);
    expect(
        sales.canOpen(
            selecting: false,
            hasCustomHandler: false,
            canUseAdminComponents: true),
        isFalse);
    expect(
        sales.canOpen(
            selecting: false,
            hasCustomHandler: true,
            canUseAdminComponents: false),
        isTrue);
  });

  test('selection requires a handler and bulk move capability', () {
    expect(admin.includeImages, isTrue);
    expect(admin.canSelect(selectionEnabled: true, canBulkMove: true), isTrue);
    expect(
        admin.canSelect(selectionEnabled: false, canBulkMove: true), isFalse);
    expect(
        admin.canSelect(selectionEnabled: true, canBulkMove: false), isFalse);
    expect(
        admin.canOpen(
            selecting: true,
            hasCustomHandler: false,
            canUseAdminComponents: false),
        isTrue);
    expect(
        admin.canOpen(
            selecting: false,
            hasCustomHandler: false,
            canUseAdminComponents: false),
        isFalse);
  });

  test('finished goods require a name and customer in that order', () {
    ItemCreationError? check(CatalogAccess access,
            {required bool finished,
            String name = '',
            bool customer = false}) =>
        validateItemCreation(
            access: access,
            requiresCustomer: finished,
            name: name,
            hasCustomer: customer);
    expect(check(sales, finished: false), ItemCreationError.restrictedGroup);
    expect(check(admin, finished: false), isNull);
    expect(check(sales, finished: true, name: '  '),
        ItemCreationError.missingName);
    expect(check(admin, finished: true, name: 'A'),
        ItemCreationError.missingCustomer);
    expect(check(sales, finished: true, name: 'A', customer: true), isNull);
  });

  test('group and unit selection keep the catalog spelling and fallback order',
      () {
    expect(matchingCatalogValue(' Kg ', ['kg', 'KG']), 'kg');
    expect(matchingCatalogValue('kg', ['pcs']), isNull);
    expect(selectedItemGroup('b', ['A', 'B', 'All Item Groups']), 'B');
    expect(selectedItemGroup('not present', ['A', 'All Item Groups']),
        'All Item Groups');
    expect(selectedItemGroup('', ['Z', 'B']), 'Z');
    expect(selectedItemGroup('A', []), isEmpty);
  });
}
