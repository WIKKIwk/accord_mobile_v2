import '../../shared/models/app_models.dart';

class ItemCatalogCache {
  static final instance = ItemCatalogCache();

  ItemCatalogSnapshot? _snapshot;

  void save(ItemCatalogSnapshot snapshot) {
    _snapshot = snapshot;
  }

  ItemCatalogSnapshot? read(int sessionRevision) {
    if (_snapshot?.sessionRevision != sessionRevision) clear();
    return _snapshot;
  }

  void clear() {
    _snapshot = null;
  }
}

class ItemCatalogSnapshot {
  ItemCatalogSnapshot({
    required this.sessionRevision,
    required this.query,
    required this.group,
    required List<SupplierItem> items,
    required this.hasMore,
  }) : items = List.unmodifiable(items);

  final int sessionRevision;
  final String query;
  final String group;
  final List<SupplierItem> items;
  final bool hasMore;
}
