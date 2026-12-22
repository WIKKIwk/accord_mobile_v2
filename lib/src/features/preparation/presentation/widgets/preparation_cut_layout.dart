import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';

import '../../../shared/presentation/widgets/cut_lane_dividers.dart';
import 'preparation_cutting_order_summary.dart';

extension HadavoyColors on ThemeData {
  Color get hadavoyText =>
      brightness == Brightness.dark ? Colors.green.shade100 : Colors.green.shade900;

  Color get hadavoySurface =>
      brightness == Brightness.dark ? Colors.green.shade900 : Colors.green.shade100;
}

/// One group spans adjacent lanes of an order or a standalone variant.
/// Metres exclude planned overruns on the order's lanes.
typedef PreparationCutGroup = ({
  String? orderId,
  int? hadavoyIndex,
  String label,
  String title,
  double width,
  int count,
  double metres,
});

class PreparationCutStrip extends StatelessWidget {
  const PreparationCutStrip(
    this.groups, {
    super.key,
    required this.extra,
    this.free = 0,
    this.over = false,
    this.onLaneLongPress,
    this.onHadavoy,
    this.locks = const {},
    this.lengths = const {},
  });

  final List<PreparationCutGroup> groups;
  final double extra, free;
  final bool over;
  final void Function(String, int)? onLaneLongPress;
  final ValueChanged<int?>? onHadavoy;
  final Map<String,Set<int>> locks;
  final Map<String,List<double>> lengths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    int flex(double width) => max(1, (width * 1000).round());
    final available = free > 1e-7 && onHadavoy != null;
    final freeText = '${preparationCuttingNumber(free)} mm';
    Widget strip(bool smallGap) => SizedBox(
      height: lengths.isEmpty ? 46 : 62,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: ColoredBox(
          color: colors.surfaceContainerHigh,
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, group) in groups.indexed)
                Expanded(
                  flex: flex(group.width * group.count),
                  child: LayoutBuilder(builder: (context, box) {
                    final stock = group.hadavoyIndex != null;
                    final foreground = stock && !over
                        ? theme.hadavoyText
                        : over
                        ? colors.onErrorContainer
                        : index.isEven
                            ? colors.onPrimaryContainer
                            : colors.onSecondaryContainer;
                    final width = '${preparationCuttingNumber(group.width)} mm';
                    final individual = lengths.isNotEmpty || box.maxWidth / group.count >= 54;
                    final background = stock && !over
                        ? theme.hadavoySurface
                        : over
                        ? colors.errorContainer
                        : index.isEven
                            ? colors.primaryContainer
                            : colors.secondaryContainer;
                    final id = group.orderId;
                    Widget cell(int i) {
                      final edit = id == null || onLaneLongPress == null
                          ? null : () => onLaneLongPress!(id, i);
                      final locked = locks[id]?.contains(i) == true;
                      final metres = stock ? group.metres : lengths[id]?[i];
                      final label = group.label.isEmpty ? group.title : group.label;
                      final length = metres == null ? null : '${preparationCuttingNumber(metres)} m';
                      return GestureDetector(
                        key: stock ? ValueKey('cut-hadavoy-${group.hadavoyIndex}')
                            : id == null ? null : ValueKey('cut-lane-$id-$i'),
                        onTap: stock && onHadavoy != null ? () => onHadavoy!(group.hadavoyIndex) : null,
                        behavior: HitTestBehavior.opaque,
                        onLongPress: edit,
                        child: Semantics(
                          excludeSemantics: true,
                          label: [
                            label, if (individual) '${i+1}-kadr',
                            individual ? width : '${group.count} × $width',
                            if (length != null) length, if (locked) 'Qulflangan',
                          ].join(' · '),
                          hint: edit == null ? null : 'Metrajni o‘zgartirish uchun bosib turing',
                          child: Center(child: FittedBox(fit: BoxFit.scaleDown,
                            child: ColoredBox(color: background,
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  if (locked) Icon(Icons.lock_outline, size: 13, color: foreground),
                                  Text(label, style: theme.textTheme.labelMedium?.copyWith(
                                      color: foreground, fontWeight: FontWeight.bold)),
                                ]),
                                Text(individual || group.count == 1 ? width : '${group.count} × $width',
                                    style: theme.textTheme.labelSmall?.copyWith(color: foreground)),
                                if (length != null)
                                  Text(length, style: theme.textTheme.labelSmall?.copyWith(
                                      color: foreground, fontWeight: FontWeight.w600)),
                              ]),
                            ),
                          )),
                        ),
                      );
                    }
                    return DecoratedBox(
                        decoration: BoxDecoration(
                          color: background,
                          border: index == 0
                              ? null
                              : Border(
                                  left: BorderSide(
                                      color: foreground, width: 1.5)),
                        ),
                        child: CustomPaint(
                          painter: CutLaneDividers(List.filled(group.count, 1),
                              foreground.withValues(alpha: .5)),
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              for (var i = 0;
                                  i < (individual ? group.count : 1);
                                  i++)
                                Expanded(child: cell(i)),
                            ],
                          ),
                        ),
                      );
                  }),
                ),
              if (extra > 0)
                Expanded(
                    flex: flex(extra),
                    child: ColoredBox(color: colors.outline)),
              if (available)
                Flexible(
                  flex: smallGap ? 0 : flex(free),
                  fit: FlexFit.tight,
                  child: SizedBox(
                    width: smallGap ? 48 : null,
                    child: Semantics(
                      button: true,
                      label: 'Hadavoy kadr qo‘shish · $freeText bo‘sh',
                      child: GestureDetector(
                        key: const ValueKey('cut-add-hadavoy'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onHadavoy!(null),
                        child: Center(child: FittedBox(fit: BoxFit.scaleDown,
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.add_circle_outline_rounded, color: colors.primary, size: 21),
                            Text(freeText, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                          ]),
                        )),
                      ),
                    ),
                  ),
                )
              else if (free > 0) Spacer(flex: flex(free)),
            ],
          ),
        ),
      ),
    );
    if (lengths.isEmpty && !available) return strip(false);
    return LayoutBuilder(builder: (context, box) {
      final width = groups.fold(extra + free, (sum,g) => sum + g.width*g.count);
      final needed = groups.fold(box.maxWidth, (w,g) =>
        g.width > 0 ? max(w, 50 * width / g.width) : w);
      final smallGap = available && needed * free / width < 48;
      if (needed <= box.maxWidth) return strip(smallGap);
      return SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: SizedBox(width: needed, child: strip(smallGap)));
    });
  }
}

class PreparationCutTable extends StatelessWidget {
  const PreparationCutTable(this.groups,
      {super.key,
      required this.notes,
      this.compact = false,
      this.twoLine = false, this.lengths = const {}});

  final Map<String, List<double>> lengths;

  final List<PreparationCutGroup> groups;
  final Iterable<Widget> Function(String orderId) notes;
  final bool compact, twoLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final caption =
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final numeric =
        (compact ? theme.textTheme.labelMedium : theme.textTheme.titleSmall)
            ?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return LayoutBuilder(builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final stacked = box.maxWidth < scaler.scale(275);
      final wideName = compact && box.maxWidth >= scaler.scale(320);
      Widget line(Widget name, String lanes, String total,
          {bool header = false, Iterable<Widget> details = const []}) {
        final style = header ? caption : numeric;
        if (twoLine) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stacked)
                name
              else
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: name),
                  const SizedBox(width: 8),
                  Text(total, style: numeric),
                ]),
              const SizedBox(height: 2),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(lanes, style: caption),
                  if (stacked) Text(total, style: numeric),
                  ...details,
                ],
              ),
            ],
          );
        }
        if (stacked) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(lanes, style: style),
                      Text(total, style: style),
                    ]),
              ]);
        }
        return Row(children: [
          Expanded(
              flex: wideName ? 6 : 5,
              child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: name)),
          Expanded(
              flex: wideName ? 3 : 4,
              child: Text(lanes, style: style, textAlign: TextAlign.center)),
          Expanded(
              flex: 3,
              child: Text(total, style: style, textAlign: TextAlign.end)),
        ]);
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (stacked && !compact)
          Text('Buyurtmalar', style: theme.textTheme.titleSmall)
        else if (!stacked && !twoLine)
          line(Text('Buyurtma', style: caption), 'Kadr × en', 'Jami metraj',
              header: true),
        for (final group in groups) ...[
          Divider(
              height: twoLine
                  ? 14
                  : compact
                      ? 10
                      : 18),
          line(
            compact
                ? Text(
                    [group.label, group.title]
                        .where((part) => part.isNotEmpty)
                        .join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: group.hadavoyIndex != null ? theme.hadavoyText : null,
                      fontWeight: FontWeight.w600,
                    ))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Text(group.label,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(color: group.hadavoyIndex != null
                                    ? theme.hadavoyText : colors.primary)),
                        if (group.title.isNotEmpty)
                          Text(group.title, style: theme.textTheme.bodyMedium),
                      ]),
            '${group.count} × ${preparationCuttingNumber(group.width)} mm',
            '${preparationCuttingNumber(group.metres)} m',
            details: twoLine && group.orderId != null
                ? notes(group.orderId!)
                : const [],
          ),
          if (lengths[group.orderId] case final values?)
            Text(values.map((m) => '${preparationCuttingNumber(m)} m').join(' · '), style: caption)
          else if (compact && group.count > 1)
            Text(
                'Har biri ${preparationCuttingNumber(group.metres / group.count)} m',
                style: caption),
          if (group.orderId case final id? when !twoLine) ...notes(id),
        ],
      ]);
    });
  }
}

class PreparationOverrunNote extends StatelessWidget {
  const PreparationOverrunNote(this.label, {super.key, this.detail, this.hadavoy = false});

  final bool hadavoy;

  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      margin: EdgeInsets.only(top: detail == null ? 4 : 8),
      padding: EdgeInsets.symmetric(
          horizontal: 10, vertical: detail == null ? 4 : 7),
      decoration: BoxDecoration(
        color: hadavoy
            ? theme.hadavoySurface
            : dark ? Colors.amber.withValues(alpha: .15) : Colors.amber.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, children: [
        Text(label,
            style: theme.textTheme.labelLarge?.copyWith(
                color: hadavoy ? theme.hadavoyText
                    : dark ? Colors.amber.shade100 : Colors.brown.shade900)),
        if (detail != null) Text(detail!, style: theme.textTheme.bodySmall),
      ]),
    );
  }
}
