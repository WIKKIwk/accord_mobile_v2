import 'package:flutter/widgets.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';
import '../../models/production_map_models.dart';
import 'order_titles.dart';

/// Every viewer uses the same order-authorized image route as the detail
/// sheet. An admin's private template cache is not an order-image authority.
class ProductionOrderCoverImage extends StatelessWidget {
  const ProductionOrderCoverImage({super.key, required this.map});

  final ProductionMapDefinition map;

  @override
  Widget build(BuildContext context) {
    final title = map.title.trim().isEmpty
        ? openedOrderPrimaryTitle(map, l10n: context.l10n)
        : map.title.trim();
    return OrderCoverThumb(
      imageUrl: MobileApi.instance.adminProductionMapOrderImageUrl(
        map.id,
        imageId: map.imageId,
      ),
      displayName: title,
      heroTag: 'production-order-cover-${map.id.trim()}',
    );
  }
}
