import '../../../../core/localization/app_localizations.dart';
import '../../logic/order_identity.dart';
import '../../models/production_map_models.dart';

String openedOrderPrimaryTitle(
  ProductionMapDefinition map, {
  AppLocalizations? l10n,
}) {
  final title = map.title.trim();
  if (title.isNotEmpty) {
    return title;
  }
  final product = orderProductTitle(map);
  if (product.isNotEmpty) {
    return product;
  }
  return l10n?.productionText('worker.order.fallback') ?? 'Zakaz';
}

String openedOrderSubtitle(
  ProductionMapDefinition map, {
  String customerName = '',
  bool includeApparatusCount = false,
  int? apparatusCountOverride,
  AppLocalizations? l10n,
}) {
  final productTitle = orderProductTitle(map);
  // Canonical customer authority: snapshot lookup first, map fallback
  // immediately. Never start empty and fill later (flicker).
  final lookupCustomer = customerName.trim();
  final customer =
      lookupCustomer.isNotEmpty ? lookupCustomer : map.customerName.trim();
  final apparatusCount = apparatusCountOverride ??
      map.nodes.where((node) => node.kind == 'apparatus').length;
  final secondaryLabel = customer.isNotEmpty
      ? customer
      : map.productCode.trim().isNotEmpty
          ? map.productCode.trim()
          : productTitle;
  return [
    if (secondaryLabel.isNotEmpty) secondaryLabel,
    if (includeApparatusCount && apparatusCount > 0)
      l10n?.productionText(
            'worker.queue.apparatus_count',
            values: {'count': apparatusCount},
          ) ??
          '$apparatusCount ta aparat',
  ].join(' • ');
}
