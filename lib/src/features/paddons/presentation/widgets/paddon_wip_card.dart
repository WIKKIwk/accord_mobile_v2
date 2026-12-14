import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/urdu_aware_text.dart';
import '../../../../core/widgets/cards/swipe_remove_card.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/worker_wip_details.dart';
import '../../logic/paddon_products.dart';
import '../paddon_display.dart';

class PaddonWipCard extends StatelessWidget {
  const PaddonWipCard({
    super.key,
    required this.slot,
    required this.batch,
    this.product,
    required this.apparatusCatalog,
    required this.viewer,
    this.selected = false,
    this.onSelect,
    required this.selectionIcon,
    this.onLongPress,
    this.onRemove,
  });

  final M3SegmentVerticalSlot slot;
  final AdminProgressBatch batch;
  final PaddonProduct? product;
  final List<AdminApparatus> apparatusCatalog;
  final SessionProfile? viewer;
  final bool selected;
  final VoidCallback? onSelect;
  final IconData selectionIcon;
  final VoidCallback? onLongPress;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final orderSummary = PaddonDisplay.orderSummary(batch, product: product);
    final card = M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      onTap: onSelect,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UrduAwareText(
                      '${context.l10n.productionText('worker.paddon.order')}: $orderSummary',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (batch.wipStatus == 'peremotka') ...[
                      const SizedBox(height: 4),
                      Text(
                        context.l10n
                            .productionText('worker.rezka.print.peremotka'),
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: scheme.error),
                      ),
                    ],
                    const SizedBox(height: 8),
                    IgnorePointer(
                      child: WorkerWipDetails(
                        batch: batch,
                        apparatusCatalog: apparatusCatalog,
                        viewer: viewer,
                      ),
                    ),
                  ],
                ),
              ),
              if (onSelect != null) ...[
                const SizedBox(width: 10),
                Icon(
                  selected ? Icons.check_circle_rounded : selectionIcon,
                  size: 28,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (onRemove == null) return card;
    return SwipeRemoveCard(
      actionKey: ValueKey('paddon-remove-wip-${batch.batchId}'),
      borderRadius: M3SegmentedListGeometry.borderRadius(
        slot,
        M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      ),
      label: context.l10n.productionText('worker.paddon.remove'),
      onRemove: onRemove!,
      child: card,
    );
  }
}
