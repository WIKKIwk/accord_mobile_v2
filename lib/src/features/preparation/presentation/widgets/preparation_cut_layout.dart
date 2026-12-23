import 'dart:async';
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
    this.laneOrder = const [],
    this.onMove,
    this.onLaneLongPress,
    this.onHadavoy,
    this.locks = const {},
    this.lengths = const {},
  });

  final List<PreparationCutGroup> groups;
  final double extra, free;
  final bool over;
  final List<String> laneOrder;
  final void Function(int, int)? onMove;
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
    Widget tile(int index, {int? lane, bool first = false, bool same = false}) {
      final group = groups[index];
      return LayoutBuilder(builder: (context, box) {
        final stock = group.hadavoyIndex != null;
        final foreground = stock && !over
            ? theme.hadavoyText
            : over
            ? colors.onErrorContainer
            : index.isEven
                ? colors.onPrimaryContainer
                : colors.onSecondaryContainer;
        final width = '${preparationCuttingNumber(group.width)} mm';
        final individual = lane != null || lengths.isNotEmpty || box.maxWidth / group.count >= 54;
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
              hint: edit == null ? null : onMove == null
                  ? 'Metrajni o‘zgartirish uchun bosib turing'
                  : 'Joyini almashtirish uchun yonga suring, metraj uchun bosib turing',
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
            border: first || same ? null : Border(
              left: BorderSide(color: foreground, width: 1.5),
            ),
          ),
          child: CustomPaint(
            painter: CutLaneDividers(
              lane == null ? List.filled(group.count, 1) : const [1],
              foreground.withValues(alpha: .5),
              leading: same,
            ),
            child: lane != null ? cell(lane) : Row(
              textDirection: TextDirection.ltr,
              children: [
                for (var i = 0; i < (individual ? group.count : 1); i++)
                  Expanded(child: cell(i)),
              ],
            ),
          ),
        );
      });
    }

    Widget strip(bool smallGap, {bool scrollable = false}) => SizedBox(
      height: lengths.isEmpty ? 46 : 62,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: ColoredBox(
          color: colors.surfaceContainerHigh,
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (laneOrder.isNotEmpty)
                Expanded(
                  flex: flex(groups.fold(0.0, (w, g) => w + g.width * g.count)),
                  child: _OrderedLanes(
                    key: ValueKey(laneOrder.join('|')),
                    scrollable: scrollable,
                    groups: groups,
                    order: laneOrder,
                    onMove: onMove,
                    tile: (group, lane, first, same) =>
                        tile(group, lane: lane, first: first, same: same),
                  ),
                )
              else
                for (final (index, group) in groups.indexed)
                  Expanded(
                    flex: flex(group.width * group.count),
                    child: tile(index, first: index == 0),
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
                          child: Text(freeText, style: theme.textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant)),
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
    if (lengths.isEmpty && !available && laneOrder.isEmpty) return strip(false);
    return LayoutBuilder(builder: (context, box) {
      final width = groups.fold(extra + free, (sum,g) => sum + g.width*g.count);
      final needed = groups.fold(box.maxWidth, (w,g) =>
        g.width > 0 ? max(w, 50 * width / g.width) : w);
      final smallGap = available && needed * free / width < 48;
      if (needed <= box.maxWidth) return strip(smallGap);
      return SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: SizedBox(width: needed, child: strip(smallGap, scrollable: true)));
    });
  }
}

class _OrderedLanes extends StatefulWidget {
  const _OrderedLanes({
    super.key,
    required this.scrollable,
    required this.groups,
    required this.order,
    required this.tile,
    required this.onMove,
  });

  final List<PreparationCutGroup> groups;
  final List<String> order;
  final bool scrollable;
  final Widget Function(int, int, bool, bool) tile;
  final void Function(int, int)? onMove;

  @override
  State<_OrderedLanes> createState() => _OrderedLanesState();
}

class _OrderedLanesState extends State<_OrderedLanes> {
  int? _from;
  double _down = 0, _pointer = 0;
  Timer? _scroll;

  @override
  void dispose() {
    _scroll?.cancel();
    super.dispose();
  }

  double _localX(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global).dx;

  void _drag(Offset global) {
    _scroll?.cancel();
    setState(() => _pointer = _localX(global));
    if (!widget.scrollable) return;
    final scroll = Scrollable.maybeOf(context, axis: Axis.horizontal);
    if (scroll == null) return;
    final box = scroll.context.findRenderObject()! as RenderBox;
    final x = box.globalToLocal(global).dx;
    final step = x < 28 ? -5.0 : x > box.size.width - 28 ? 5.0 : 0.0;
    if (step == 0) return;
    _scroll = Timer.periodic(const Duration(milliseconds: 20), (timer) {
      if (!mounted || !scroll.mounted || _from == null) return timer.cancel();
      final p = scroll.position;
      final next = (p.pixels + step).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (next == p.pixels) return timer.cancel();
      p.jumpTo(next);
      setState(() => _pointer = _localX(global));
    });
  }

  @override
  Widget build(BuildContext context) {
    final slots = <({int group, int lane, String id})>[];
    var stock = 0;
    for (final (group, g) in widget.groups.indexed) {
      for (var i = 0; i < g.count; i++) {
        slots.add((group: group, lane: i, id: g.orderId ?? '@${stock++}'));
      }
    }
    final ordered = <({int group, int lane, String id})>[];
    for (final id in widget.order) {
      final i = slots.indexWhere((slot) => slot.id == id);
      if (i >= 0) ordered.add(slots.removeAt(i));
    }
    ordered.addAll(slots);
    final total = ordered.fold(0.0, (sum, s) => sum + widget.groups[s.group].width);
    final canMove = widget.onMove != null && ordered.length > 1;
    return LayoutBuilder(builder: (context, box) {
      final widths = [
        for (final s in ordered) box.maxWidth * widget.groups[s.group].width / total,
      ];
      int hit(double x) {
        for (final (i, width) in widths.indexed) {
          x -= width;
          if (x < 0) return i;
        }
        return widths.length - 1;
      }
      final from = _from;
      final positions = List.generate(ordered.length, (i) => i);
      if (from != null) positions.insert(hit(_pointer), positions.removeAt(from));
      var left = 0.0;
      final children = <Widget>[];
      Widget? lifted;
      for (final (index, i) in positions.indexed) {
        final s = ordered[i];
        final active = i == from;
        final same = index > 0 && ordered[positions[index - 1]].group == s.group;
        final tile = widget.tile(s.group, s.lane, index == 0, same);
        final origin = widths.take(i).fold(0.0, (sum, w) => sum + w);
        final item = AnimatedPositioned(
          key: ValueKey(i),
          duration: from == null || active ? Duration.zero : const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          left: active ? (origin + _pointer - _down).clamp(0.0, max(0.0, box.maxWidth - widths[i])) : left,
          width: widths[i], top: 0, bottom: 0,
          child: active ? Material(elevation: 5, child: tile) : tile,
        );
        if (active) {
          lifted = item;
        } else {
          children.add(item);
        }
        left += widths[i];
      }
      void finish(bool commit) {
        _scroll?.cancel();
        final source = _from;
        if (source == null) return;
        final target = hit(_pointer);
        setState(() => _from = null);
        if (commit && source != target) widget.onMove?.call(source, target);
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragDown: !canMove ? null : (d) => _down = _localX(d.globalPosition),
        onHorizontalDragStart: !canMove ? null : (d) {
          _from = hit(_down);
          _drag(d.globalPosition);
        },
        onHorizontalDragUpdate: !canMove ? null : (d) => _drag(d.globalPosition),
        onHorizontalDragCancel: !canMove ? null : () => finish(false),
        onHorizontalDragEnd: !canMove ? null : (_) => finish(true),
        child: Stack(children: [...children, if (lifted != null) lifted]),
      );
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
