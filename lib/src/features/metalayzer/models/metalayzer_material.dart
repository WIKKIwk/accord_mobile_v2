class MetalayzerMaterial {
  const MetalayzerMaterial({
    this.stockId,
    this.work = const {},
    required this.barcode,
    required this.itemCode,
    required this.itemName,
    required this.warehouse,
    required this.qty,
    required this.uom,
    required this.isMetalayzer,
  });

  final Map<String,dynamic> work;
  final String? stockId;
  final String barcode, itemCode, itemName, warehouse, uom;
  final double qty;
  final bool isMetalayzer;

  factory MetalayzerMaterial.fromJson(Map<String, dynamic> json,
      {bool allowZero = false}) {
    final barcode = json['barcode'];
    final flag = json['is_metalayzer'];
    final qty = json['qty'];
    if (barcode is! String ||
        barcode.trim().isEmpty ||
        flag is! bool ||
        qty is! num ||
        !qty.isFinite ||
        (allowZero ? qty < 0 : qty <= 0)) {
      throw const FormatException('Xomashyo ma’lumotlari olinmadi');
    }
    return MetalayzerMaterial(
      stockId: json['stock_id'] as String?,
      work: json['work'] as Map<String,dynamic>? ?? const {},
      barcode: barcode,
      itemCode: json['item_code'] as String? ?? '',
      itemName: json['item_name'] as String? ?? '',
      warehouse: json['warehouse'] as String? ?? '',
      qty: qty.toDouble(),
      uom: json['uom'] as String? ?? '',
      isMetalayzer: flag,
    );
  }
}
