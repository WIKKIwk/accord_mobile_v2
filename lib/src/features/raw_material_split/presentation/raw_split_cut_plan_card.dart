import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/localization/urdu_aware_text.dart';
import '../models/raw_material_split_models.dart';

class RawSplitCutPlanCard extends StatelessWidget {
  const RawSplitCutPlanCard({super.key, required this.cut, this.apparatusName});

  final RawSplitGuidedCut cut;
  final String? apparatusName;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: RawSplitCutPlan(cut: cut, apparatusName: apparatusName),
      ),
    );
  }
}

class RawSplitCutPlan extends StatelessWidget {
  const RawSplitCutPlan({super.key, required this.cut, this.apparatusName});

  final RawSplitGuidedCut cut;
  final String? apparatusName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final positions = cut.cutPositions.map(rawSplitDisplay).toList();
    final machine = cut.stage == 'large' ? 'Katta Rezka' : 'Kichik Rezka';
    final emphasis = text.titleLarge?.copyWith(
      color: colors.primary,
      fontWeight: FontWeight.w700,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UrduAwareText('Kesim sxemasi', style: text.titleSmall),
        if (apparatusName case final name?)
          UrduAwareText('$machine · $name', style: text.bodySmall),
        const SizedBox(height: 6),
        if (positions.length == 1)
          UrduAwareText('${positions.single} mm da kesing', style: emphasis)
        else if (positions.isNotEmpty) ...[
          UrduAwareText('Kesim nuqtalari', style: text.titleMedium),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            textDirection: TextDirection.ltr,
            children: [
              for (final position in positions)
                UrduAwareText('$position mm', style: emphasis),
            ],
          ),
        ],
        const SizedBox(height: 4),
        UrduAwareText(
          'O‘lchovni birinchi kadrning chap chetidan boshlang.',
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        _CutStrip(widths: [for (final output in cut.outputs) output.width]),
        if (!cut.allowsZeroWaste) ...[
          const SizedBox(height: 10),
          UrduAwareText(
            'Chet qirqimi jami · ${rawSplitDisplay(cut.trim)} mm',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class _CutStrip extends StatelessWidget {
  const _CutStrip({required this.widths});

  final List<String> widths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: math.max(48.0, scaler.scale(32) + 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Row(
          // The first section is physically on the left, including in Urdu.
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widths.length; i++)
              Expanded(
                flex: rawSplitQuantity(widths[i]).toInt(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: i.isEven
                        ? colors.primaryContainer
                        : colors.secondaryContainer,
                    border: i == 0
                        ? null
                        : Border(
                            left: BorderSide(color: colors.primary, width: 2),
                          ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < scaler.scale(68)) {
                        return const SizedBox.shrink();
                      }
                      final style = theme.textTheme.labelMedium?.copyWith(
                        color: i.isEven
                            ? colors.onPrimaryContainer
                            : colors.onSecondaryContainer,
                      );
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                UrduAwareText('${i + 1}-rulon', style: style),
                                Text('${rawSplitDisplay(widths[i])} mm',
                                    style: style),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String rawSplitLaneSummary(List<({String code, String width})> lanes) {
  final groups = <({String code, String width, int count})>[];
  for (final lane in lanes) {
    final last = groups.lastOrNull;
    if (last != null && last.code == lane.code && last.width == lane.width) {
      groups[groups.length - 1] =
          (code: lane.code, width: lane.width, count: last.count + 1);
    } else {
      groups.add((code: lane.code, width: lane.width, count: 1));
    }
  }
  return groups.map((lane) {
    final count = lane.count > 1 ? '${lane.count} × ' : '';
    return '${lane.code} · $count${rawSplitDisplay(lane.width)} mm';
  }).join(' + ');
}
