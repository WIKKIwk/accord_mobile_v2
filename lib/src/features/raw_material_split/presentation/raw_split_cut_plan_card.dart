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
  const RawSplitCutPlan({
    super.key,
    required this.cut,
    this.apparatusName,
    this.showLaneDetails = false,
  });

  final RawSplitGuidedCut cut;
  final String? apparatusName;
  final bool showLaneDetails;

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
        _CutStrip(cut: cut, showLaneDetails: showLaneDetails),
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
  const _CutStrip({required this.cut, required this.showLaneDetails});

  final RawSplitGuidedCut cut;
  final bool showLaneDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final labelStyle = theme.textTheme.labelMedium!;
    final widths =
        cut.outputs.map((o) => rawSplitQuantity(o.width).toInt()).toList();
    final totalWidth = widths.fold(0, (sum, width) => sum + width);
    final labels = [
      for (final (i, output) in cut.outputs.indexed)
        (
          title: '${i + 1}-rulon',
          width: '${rawSplitDisplay(output.width)} mm',
          count: '${output.lanes.length} ta kadr',
          lanes: showLaneDetails ? rawSplitLaneSummary(output.lanes) : '',
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        var showInside = showLaneDetails;
        var height = math.max(48.0, scaler.scale(32) + 12);
        if (showInside) {
          for (final (i, label) in labels.indexed) {
            final available =
                constraints.maxWidth * widths[i] / totalWidth - 12;
            final painter = TextPainter(
              text: TextSpan(
                text: [label.title, label.width, label.count, label.lanes]
                    .join('\n'),
                style: labelStyle,
              ),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout();
            showInside = showInside && painter.width <= available;
            height = math.max(height, painter.height + 12);
            painter.dispose();
            if (!showInside) break;
          }
          if (!showInside) height = math.max(48.0, scaler.scale(32) + 12);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  // The first section is physically on the left, including in Urdu.
                  textDirection: TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, label) in labels.indexed)
                      Expanded(
                        flex: widths[i],
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: i.isEven
                                ? colors.primaryContainer
                                : colors.secondaryContainer,
                            border: i == 0
                                ? null
                                : Border(
                                    left: BorderSide(
                                        color: colors.primary, width: 2),
                                  ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final style = labelStyle.copyWith(
                                color: i.isEven
                                    ? colors.onPrimaryContainer
                                    : colors.onSecondaryContainer,
                              );
                              if (showLaneDetails && !showInside) {
                                return box.maxWidth < scaler.scale(24)
                                    ? const SizedBox.shrink()
                                    : Center(
                                        child: Text('${i + 1}', style: style));
                              }
                              if (!showInside &&
                                  box.maxWidth < scaler.scale(68)) {
                                return const SizedBox.shrink();
                              }
                              final content = Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  UrduAwareText(label.title, style: style),
                                  Text(label.width, style: style),
                                  if (showInside) ...[
                                    Text(label.count, style: style),
                                    if (label.lanes.isNotEmpty)
                                      Text(label.lanes, style: style),
                                  ],
                                ],
                              );
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: showInside
                                      ? content
                                      : FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: content),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (showLaneDetails && !showInside)
              for (final label in labels)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      Text(label.title,
                          style:
                              labelStyle.copyWith(fontWeight: FontWeight.w600)),
                      Text(label.width, style: labelStyle),
                      Text(label.count, style: labelStyle),
                      if (label.lanes.isNotEmpty)
                        Text(label.lanes, style: labelStyle),
                    ],
                  ),
                ),
          ],
        );
      },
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
