part of 'app_models.dart';

/// Supplemental display data. Location and checkout IDs remain the write keys.
class QolipIdentity {
  const QolipIdentity([this.data = const {}]);
  final Map<String, dynamic> data;

  factory QolipIdentity.fromJson(Object? raw) => raw is Map
      ? QolipIdentity(raw.cast<String, dynamic>())
      : const QolipIdentity();

  String get id => data['set_id']?.toString().trim() ?? '';
  String get name => data['set_name']?.toString().trim() ?? '';
  int get size => (data['set_size'] as num?)?.toInt() ?? 0;
  String get reason => data['reason']?.toString() ?? '';
  String get source => data['source']?.toString() ?? '';
  bool get onLoan => source == 'checkout';
  bool get inStock => data['in_stock'] == true;
  String get title => name.isEmpty ? id : name;
  Iterable<Map<String, dynamic>> _rows(String field) =>
      (data[field] as List? ?? const [])
          .whereType<Map>()
          .map((v) => v.cast<String, dynamic>());
  Iterable<Map<String, dynamic>> get products => _rows('products');
  Iterable<Map<String, dynamic>> get usage => _rows('usage');
  Iterable<String> get names => products
      .map((p) => p['name']?.toString() ?? '')
      .where((s) => s.isNotEmpty)
      .toSet();
  Iterable<String> get searchFields sync* {
    yield id;
    yield name;
    for (final row in [...products, ...usage]) {
      yield* row.values.whereType<String>();
    }
  }

  String get description =>
      [title, ...names].where((s) => s.isNotEmpty).toSet().join(' · ');
  String get activity => usage
      .map((r) => [r['product'], r['apparatus'], r['worker']]
          .whereType<String>()
          .where((v) => v.isNotEmpty)
          .join(' · '))
      .join('\n');
}
