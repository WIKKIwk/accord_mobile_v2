part of 'opening_wip_screen.dart';

String _openingWipBatchTitle(AdminOpeningWipBatch batch) {
  final name = batch.labelItemName.trim();
  return name.isEmpty ? 'Opening WIP #${batch.sequenceNo}' : name;
}

String _openingWipStatusLabel(BuildContext context, String status) {
  return switch (status.trim().toLowerCase()) {
    'waiting' => context.l10n.adminText('wip.status.waiting'),
    'in_use' => context.l10n.adminText('wip.status.in_use'),
    'processed' => context.l10n.adminText('wip.status.processed'),
    _ => context.l10n.adminText('wip.unspecified'),
  };
}

String _openingWipReprintError(BuildContext context, Object error) {
  if (error is MobileApiException && error.message.trim().isNotEmpty) {
    return error.message.trim();
  }
  if (error is StateError) {
    final message = error.message.toString().trim();
    if (message.isNotEmpty) return message;
  }
  return context.l10n.adminText('production.opening_wip.reprint_failed');
}

String _openingWipOrderLabel(ProductionMapSaved? order, String orderId) {
  final number = order?.map.orderNumber.trim() ?? '';
  final id = number.isEmpty ? orderId.trim() : number;
  final title = order?.map.title.trim() ?? '';
  if (id.isEmpty) return title.isEmpty ? '-' : title;
  return title.isEmpty ? id : '$id • $title';
}

String _openingWipQuantityText(AdminOpeningWipBatch batch) {
  final values = <String>[];
  if (batch.finishedGoodsMeter != null) {
    values.add(
      formatQuantityWithUnit(
        batch.finishedGoodsMeter!,
        'm',
        trimTrailingZeros: true,
      ),
    );
  }
  if (batch.finishedGoodsKg != null) {
    values.add(
      formatQuantityWithUnit(
        batch.finishedGoodsKg!,
        'kg',
        trimTrailingZeros: true,
      ),
    );
  }
  if (values.isEmpty && batch.quantity != null) {
    values.add(
      formatQuantityWithUnit(
        batch.quantity!,
        batch.uom,
        trimTrailingZeros: true,
      ),
    );
  }
  return values.isEmpty ? '-' : values.join(' • ');
}

String _openingWipQuantityBasisText(
  BuildContext context,
  AdminOpeningWipQuantityBasis basis,
) {
  return context.l10n.adminText(
    'production.opening_wip.basis_${basis.apiValue}',
  );
}

String _openingWipDash(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? '-' : trimmed;
}

String _firstNonEmpty(Iterable<String> values) {
  for (final value in values) {
    if (value.trim().isNotEmpty) return value.trim();
  }
  return '';
}
