import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import '../logic/paddon_products.dart';

typedef PaddonApparatusLoader = Future<List<AdminApparatus>> Function();

/// Display formatting only: batch identities and quantities remain unchanged.
class PaddonDisplay {
  static String orderSummary(AdminProgressBatch batch,
      {PaddonProduct? product}) {
    final payloadNumber = product != null && product.orderNumber.isNotEmpty
        ? product.orderNumber
        : batch.payloadJson['order_number']?.toString().trim() ?? '';
    final orderId = batch.orderId.trim();
    final number = payloadNumber.isNotEmpty
        ? payloadNumber
        : RegExp(r'^zakaz-(\d+)$').firstMatch(orderId)?.group(1) ??
            (RegExp(r'^\d+$').hasMatch(orderId) ? orderId : '—');
    final title = product?.name ?? paddonOrderTitle(batch);
    return '$number - ${title.isEmpty ? '—' : title}';
  }

  static String apparatusOrLocation(
    String value,
    List<AdminApparatus> catalog,
    AppLocalizations l10n,
  ) {
    String name(String id) {
      for (final apparatus in catalog) {
        if (apparatus.id.trim() == id ||
            apparatus.physicalAssetId.trim() == id ||
            apparatus.workUnitId.trim() == id) {
          final label = apparatus.name.trim();
          if (label.isNotEmpty && !label.contains('apparatus:')) return label;
        }
      }
      return l10n.adminText('wip.unspecified');
    }

    final text = value.trim();
    if (text.isEmpty) return '';
    return text.replaceAllMapped(
      RegExp(r'apparatus:[a-zA-Z0-9_.:-]+', caseSensitive: false),
      (match) => name(match[0]!),
    );
  }
}
