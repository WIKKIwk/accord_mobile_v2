import 'package:flutter/material.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/display/labeled_metric.dart';
import '../../../../core/widgets/paddon_weight_totals.dart';
import '../../../../core/widgets/paddon_widgets.dart';
import '../../../shared/models/app_models.dart';
import '../paddon_display.dart';
import 'paddon_bobina_summary.dart';

class PaddonDetailHeader extends StatelessWidget {
  const PaddonDetailHeader({
    super.key,
    required this.snapshot,
    required this.apparatus,
    required this.onPrintQr,
    required this.printingQr,
    required this.selectedBobinaWeightUnits,
    required this.onBobinaWeightSelected,
    this.pendingScanCount,
    this.onReviewScans,
    this.onUnlock,
  });

  final AdminPaddonSnapshot snapshot;
  final List<AdminApparatus> apparatus;
  final VoidCallback? onPrintQr;
  final bool printingQr;
  final int? selectedBobinaWeightUnits;
  final ValueChanged<int> onBobinaWeightSelected;
  final int? pendingScanCount;
  final VoidCallback? onReviewScans;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final paddon = snapshot.paddon;
    final creatorName = paddon.createdByDisplayName.trim();
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return PaddonPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paddon.code,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (paddon.containsPeremotka) ...[
                      const SizedBox(height: 4),
                      Text(
                        context.l10n
                            .productionText('worker.rezka.print.peremotka'),
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: scheme.error),
                      ),
                    ],
                    if (paddon.location.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 18,
                            color: scheme.onSurface,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              PaddonDisplay.apparatusOrLocation(
                                paddon.location,
                                apparatus,
                                context.l10n,
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.topRight,
                  child: FilledButton.icon(
                    key: const ValueKey('paddon-print-qr'),
                    onPressed: onPrintQr,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: printingQr
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.qr_code_2_rounded, size: 18),
                    label: Text(context.l10n.productionText(
                      'worker.paddon.print.short',
                    )),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            key: const ValueKey('paddon-created-by'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.person_outline, size: 20, color: scheme.onSurface),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.productionText('worker.paddon.created_by'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      creatorName.isEmpty
                          ? context.l10n.adminText('wip.unspecified')
                          : creatorName,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PaddonWeightTotals(
              key: const ValueKey('paddon-detail-weights'), paddon: paddon),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (paddon.isLocked)
                ActionChip(
                  key: const ValueKey('paddon-unlock'),
                  avatar: const Icon(Icons.lock_outline, size: 18),
                  label:
                      Text(context.l10n.productionText('worker.paddon.locked')),
                  onPressed: onUnlock,
                ),
              LabeledMetric(
                label: 'WIP',
                value: '${snapshot.items.length}',
              ),
            ],
          ),
          if (pendingScanCount != null) ...[
            const SizedBox(height: 10),
            ActionChip(
              key: const ValueKey('paddon-pending-scans'),
              avatar: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text(context.l10n.productionText(
                'worker.paddon.scan.pending',
                values: {'count': pendingScanCount!},
              )),
              onPressed: onReviewScans,
            ),
          ],
          if (snapshot.items.isNotEmpty) ...[
            const SizedBox(height: 16),
            Divider(
              height: 1,
              color: scheme.onSurface.withValues(alpha: 0.14),
            ),
            const SizedBox(height: 14),
            PaddonBobinaSummary(
              items: snapshot.items,
              selectedWeightUnits: selectedBobinaWeightUnits,
              onWeightSelected: onBobinaWeightSelected,
            ),
          ],
          if (paddon.note.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              paddon.note,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
