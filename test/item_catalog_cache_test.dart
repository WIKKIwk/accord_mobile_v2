import 'package:accord_mobile_v2/src/features/catalog/state/item_catalog_cache.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const item = SupplierItem(code: 'P1', name: 'PET', uom: 'kg', warehouse: 'A');
  ItemCatalogSnapshot snapshot(List<SupplierItem> items) => ItemCatalogSnapshot(
      sessionRevision: 3,
      query: 'pe',
      group: 'Film',
      items: items,
      hasMore: true);
  test('cached search and group retain the original rows', () {
    final cache = ItemCatalogCache();
    final items = [item];
    cache.save(snapshot(items));
    items.clear();
    final result = cache.read(3)!;
    expect(result.items, [item]);
    expect(result.items.clear, throwsUnsupportedError);
    expect(result.query, 'pe');
    expect(result.group, 'Film');
    expect(result.hasMore, isTrue);
    cache.clear();
    expect(cache.read(3), isNull);
  });
  test('changing session revision discards all catalog data', () {
    final cache = ItemCatalogCache();
    cache.save(snapshot([item]));
    expect(cache.read(4), isNull);
    expect(cache.read(3), isNull);
  });
}
