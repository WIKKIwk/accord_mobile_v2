import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/localization/urdu_aware_text.dart';
import '../../../core/widgets/lists/expandable_section_header.dart';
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
    this.orderTitles = const {},
  });

  final RawSplitGuidedCut cut;
  final String? apparatusName;
  final bool showLaneDetails;
  final Map<String, String> orderTitles;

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
        if (showLaneDetails &&
            cut.outputs.any((output) => output.lanes.isNotEmpty))
          _CutOrderDetails(cut: cut, orderTitles: orderTitles),
      ],
    );
  }
}

class _CutOrderDetails extends StatefulWidget {
  const _CutOrderDetails({required this.cut, required this.orderTitles});

  final RawSplitGuidedCut cut;
  final Map<String, String> orderTitles;

  @override
  State<_CutOrderDetails> createState() => _CutOrderDetailsState();
}

class _CutOrderDetailsState extends State<_CutOrderDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpandableSectionHeader(
          title: localizeUrduUiText('Buyurtmalar tafsiloti'),
          padding: const EdgeInsets.symmetric(vertical: 14),
          titleStyle: text.titleSmall,
          expanded: _expanded,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, output) in widget.cut.outputs.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UrduAwareText(
                              '${i + 1}-rulon · ${rawSplitDisplay(output.width)} mm · '
                              '${output.lanes.length} ta kadr',
                              style: text.titleSmall,
                            ),
                            Text(
                                rawSplitLaneSummary(output.lanes,
                                    orderTitles: widget.orderTitles),
                                style: text.bodySmall),
                          ],
                        ),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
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
          lanes: [
            for (final lane in output.lanes)
              (
                flex: rawSplitQuantity(lane.width).toInt(),
                width: '${rawSplitDisplay(lane.width)} mm',
              ),
          ],
        ),
    ];
    Size measure(String value) {
      if (value.isEmpty) return Size.zero;
      final painter = TextPainter(
        text: TextSpan(text: value, style: labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        var showInside = showLaneDetails;
        var height = math.max(48.0, scaler.scale(32) + 12);
        if (showInside) {
          var headerHeight = 0.0;
          var laneHeight = 0.0;
          for (final (i, label) in labels.indexed) {
            final available = constraints.maxWidth * widths[i] / totalWidth;
            final title = measure(label.title);
            final width = measure(label.lanes.length > 1 ? label.width : '');
            if (label.lanes.isEmpty ||
                math.max(title.width, width.width) + 12 > available) {
              showInside = false;
              break;
            }
            headerHeight = math.max(headerHeight, title.height + width.height);
            final laneTotal =
                label.lanes.fold(0, (sum, lane) => sum + lane.flex);
            for (final lane in label.lanes) {
              final laneSize = measure(lane.width);
              if (laneSize.width + 6 > available * lane.flex / laneTotal) {
                showInside = false;
                break;
              }
              laneHeight = math.max(laneHeight, laneSize.height);
            }
            if (!showInside) break;
          }
          if (showInside) {
            height = math.max(height, headerHeight + laneHeight + 16);
          }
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
                              final laneWidths = [
                                for (final lane in label.lanes) lane.flex,
                              ];
                              final dividerColor =
                                  style.color!.withValues(alpha: 0.55);
                              if (showInside) {
                                return Column(
                                  children: [
                                    const SizedBox(height: 5),
                                    UrduAwareText(label.title, style: style),
                                    if (label.lanes.length > 1)
                                      Text(label.width, style: style),
                                    Expanded(
                                      child: CustomPaint(
                                        painter: _LaneDividers(
                                            laneWidths, dividerColor),
                                        child: Row(
                                          textDirection: TextDirection.ltr,
                                          children: [
                                            for (final lane in label.lanes)
                                              Expanded(
                                                flex: lane.flex,
                                                child: Center(
                                                  child: Text(lane.width,
                                                      style: style),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                );
                              }
                              if (showLaneDetails) {
                                return CustomPaint(
                                  painter:
                                      _LaneDividers(laneWidths, dividerColor),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: box.maxWidth < scaler.scale(24)
                                        ? const SizedBox.shrink()
                                        : Text('${i + 1}', style: style),
                                  ),
                                );
                              }
                              if (box.maxWidth < scaler.scale(68)) {
                                return const SizedBox.shrink();
                              }
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        UrduAwareText(label.title,
                                            style: style),
                                        Text(label.width, style: style),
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
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Draw only the internal lane boundaries. Solid borders separate output rolls.
class _LaneDividers extends CustomPainter {
  const _LaneDividers(this.widths, this.color);

  final List<int> widths;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (widths.length <= 1) return;
    final totalWidth = widths.fold(0, (sum, width) => sum + width);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    var offset = 0;
    for (var i = 0; i < widths.length - 1; i++) {
      offset += widths[i];
      final x = size.width * offset / totalWidth;
      for (var y = 3.0; y < size.height - 2; y += 7) {
        canvas.drawLine(
            Offset(x, y), Offset(x, math.min(y + 4, size.height - 2)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_LaneDividers oldDelegate) =>
      oldDelegate.color != color || oldDelegate.widths != widths;
}

String rawSplitLaneSummary(
  List<({String code, String width})> lanes, {
  Map<String, String> orderTitles = const {},
}) {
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
    final title = orderTitles[lane.code]?.trim() ?? '';
    return [
      lane.code,
      if (title.isNotEmpty) title,
      '$count${rawSplitDisplay(lane.width)} mm',
    ].join(' · ');
  }).join(' + ');
}
