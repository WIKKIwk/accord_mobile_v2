import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/cards/summary_card.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../logic/paddon_products.dart';

class PaddonProductSummary extends StatelessWidget {
  const PaddonProductSummary({super.key, required this.items});

  final List<AdminProgressBatch> items;

  @override
  Widget build(BuildContext context) {
    final totals = paddonProductTotals(items);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Column(
      key: const ValueKey('paddon-product-summary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.productionText('worker.paddon.product_net'),
          style:
              theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        M3SegmentSpacedColumn(
          children: [
            for (final (index, total) in totals.indexed)
              _row(context, total, index, totals.length),
          ],
        ),
      ],
    );
  }

  Widget _row(
      BuildContext context, PaddonProductTotal total, int index, int count) {
    final (:product, :rolls, :netUnits) = total;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final slot =
        M3SegmentedListGeometry.standaloneListSlotForIndex(index, count);
    return SummaryCard(
      key: product.code.isEmpty
          ? null
          : ValueKey('paddon-product-${product.code}'),
      slot: slot,
      cornerRadius:
          M3SegmentedListGeometry.cornerRadiusForSlot(slot, large: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      backgroundColor: theme.colorScheme.surfaceContainer,
      showChevron: false,
      title: product.name.isEmpty ? '—' : product.name,
      titleMaxLines: 4,
      titleStyle:
          theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      subtitle: [
        if (product.code.isNotEmpty && product.code != product.name)
          product.code,
        l10n.productionText('worker.paddon.active.rolls',
            values: {'count': rolls}),
      ].join(' • '),
      value: netUnits == null
          ? l10n.productionText('worker.paddon.bobina_unknown')
          : formatQuantityWithUnit(netUnits / 1000000, 'kg',
              decimalPlaces: 6, trimTrailingZeros: true),
      valueMaxLines: 2,
      valueStyle: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.primary,
      ),
    );
  }
}
