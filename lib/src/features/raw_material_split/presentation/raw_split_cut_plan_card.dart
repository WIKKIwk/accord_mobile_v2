import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/localization/urdu_aware_text.dart';
import '../../../core/widgets/lists/expandable_section_header.dart';
import '../../preparation/presentation/widgets/preparation_cut_layout.dart';
import '../../preparation/presentation/widgets/preparation_cutting_order_summary.dart';
import '../../shared/presentation/widgets/cut_lane_dividers.dart';
import '../models/raw_material_split_models.dart';

Iterable<Widget> rawSplitOverrunNotes(Map<RawSplitOverrun, int> overruns,
    {Map<String, String> orderTitles = const {}}) sync* {
  for (final entry in overruns.entries) {
    final tail = entry.key;
    final hadavoy = tail.code == 'Hadavoy' && (tail.orderId ?? '').isEmpty;
    final title = hadavoy ? '' : orderTitles[tail.code]?.trim() ?? '';
    final count = entry.value > 1 ? '${entry.value} × ' : '';
    final start = tail.after == '0' ? 'To‘liq' : '${tail.after} m dan keyin';
    yield PreparationOverrunNote(
      '${tail.code}${title.isEmpty ? '' : ' · $title'} · $start',
      hadavoy: hadavoy,
      detail: '$count${tail.metres} m astatka',
    );
  }
}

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
          UrduAwareText(
            'Chapdan ${groupCuttingDigits(positions.single)} mm masofada kesing',
            style: emphasis,
          )
        else if (positions.isNotEmpty) ...[
          UrduAwareText('Chapdan o‘lchangan kesim nuqtalari', style: text.titleMedium),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            textDirection: TextDirection.ltr,
            children: [
              for (final position in positions)
                UrduAwareText('${groupCuttingDigits(position)} mm', style: emphasis),
            ],
          ),
        ],
        const SizedBox(height: 12),
        _CutStrip(cut: cut, showLaneDetails: showLaneDetails),
        if (!cut.allowsZeroWaste) ...[
          const SizedBox(height: 10),
          UrduAwareText(
            'Chet qirqimi jami · ${rawSplitDisplay(cut.trim)} mm',
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
        ...rawSplitOverrunNotes(cut.overruns, orderTitles: orderTitles),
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
                                style: text.bodySmall?.copyWith(
                                  color: output.lanes.any((lane) => lane.hadavoy)
                                      ? Theme.of(context).hadavoyText : null,
                                )),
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
          stock: output.lanes.isNotEmpty && output.lanes.every((lane) => lane.hadavoy),
          title: '${i + 1}-rulon',
          width: '${rawSplitDisplay(output.width)} mm',
          count: '${output.lanes.length} ta kadr',
          lanes: [
            for (final lane in output.lanes)
              (
                stock: lane.hadavoy,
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
                            color: label.stock
                                ? theme.hadavoySurface
                                : i.isEven
                                ? colors.primaryContainer
                                : colors.secondaryContainer,
                            border: i == 0
                                ? null
                                : Border(
                                    left: BorderSide(
                                        color: colors.primary, width: 2),
                                  ),
                          ),
                          child: Stack(fit: StackFit.expand, children: [
                            if (!label.stock && label.lanes.any((lane) => lane.stock))
                              Row(
                                textDirection: TextDirection.ltr,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final lane in label.lanes)
                                    Expanded(
                                      flex: lane.flex,
                                      child: ColoredBox(color: lane.stock
                                          ? theme.hadavoySurface : Colors.transparent),
                                    ),
                                ],
                              ),
                            LayoutBuilder(
                              builder: (context, box) {
                                final style = labelStyle.copyWith(
                                  color: label.stock
                                      ? theme.hadavoyText
                                      : i.isEven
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
                                          painter: CutLaneDividers(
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
                                        CutLaneDividers(laneWidths, dividerColor),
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
                          ]),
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

String rawSplitLaneSummary(
  List<RawSplitLane> lanes, {
  Map<String, String> orderTitles = const {},
}) {
  final groups = <({RawSplitLane lane, int count})>[];
  for (final lane in lanes) {
    final last = groups.lastOrNull;
    if (last != null && last.lane == lane) {
      groups[groups.length - 1] =
          (lane: lane, count: last.count + 1);
    } else {
      groups.add((lane: lane, count: 1));
    }
  }
  return groups.map((group) {
    final lane = group.lane;
    final count = group.count > 1 ? '${group.count} × ' : '';
    final title = lane.hadavoy ? '' : orderTitles[lane.code]?.trim() ?? '';
    return [
      lane.code,
      if (title.isNotEmpty) title,
      '$count${rawSplitDisplay(lane.width)} mm',
    ].join(' · ');
  }).join(' + ');
}
