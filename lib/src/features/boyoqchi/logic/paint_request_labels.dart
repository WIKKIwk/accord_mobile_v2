import '../models/returned_paint_models.dart';

String paintRequestOrderLabel(ReturnedPaintRequest request) {
  final name = request.orderName.trim();
  final code = request.orderCode.trim();
  if (name.isNotEmpty && code.isNotEmpty) return '$name — #$code';
  if (name.isNotEmpty) return name;
  if (code.isNotEmpty) return '#$code';
  return request.orderId.trim().isEmpty ? '—' : request.orderId.trim();
}
