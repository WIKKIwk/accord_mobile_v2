import 'dart:math';

/// Widths are expressed in millimetres and lengths in linear metres.
typedef CutOrder = ({String id, double width, double metres});

class CuttingLimits {
  const CuttingLimits(this.minimum, this.maximum, {this.extra = 0});
  final double minimum, maximum, extra;

  static CuttingLimits? fromSettings(
      Map<String, dynamic>? settings, int micron) {
    final minM = settings?['mouth_width_min_m'];
    final maxM = settings?['mouth_width_max_m'];
    if (minM is! num ||
        maxM is! num ||
        !minM.isFinite ||
        !maxM.isFinite ||
        minM <= 0 ||
        maxM < minM ||
        !(maxM * 1000).isFinite) return null;
    double extra = 0;
    for (final rule in settings?['width_rules'] as List? ?? const []) {
      if (rule
          case {
            'from_micron': final num low,
            'to_micron': final num high,
            'extra_mm': final num mm
          } when micron >= low && micron <= high) {
        if (!mm.isFinite || mm < 0) return null;
        extra = mm.toDouble();
        break;
      }
    }
    return CuttingLimits(minM * 1000.0, maxM * 1000.0, extra: extra);
  }
}

class CuttingRun {
  const CuttingRun(this.lanes, this.width, this.metres);
  final Map<String, int> lanes;

  /// Occupied width, including the micron allowance once across the master roll.
  final double width;
  final double metres;
  double output(String id) => (lanes[id] ?? 0) * metres;
}

CuttingRun manualCuttingRun(
    List<CutOrder> orders, Map<String, int> lanes, CuttingLimits limits) {
  var width = 0.0;
  var metres = double.infinity;
  final used = <String, int>{};
  for (final order in orders) {
    final count = lanes[order.id] ?? 0;
    if (count <= 0) continue;
    used[order.id] = count;
    width += order.width * count;
    metres = min(metres, order.metres / count);
  }
  if (used.isEmpty) return const CuttingRun({}, 0, 0);
  return CuttingRun(used, width + limits.extra, metres);
}

// Pack unbounded lane widths into the available web. Divide by their common
// unit for an exact knapsack on ordinary order sizes. For high-precision
// dimensions round bins conservatively and fill the actual residual below.
Map<String, int> fillCuttingLanes(List<CutOrder> orders, CuttingLimits limits,
    {Map<String, int> pinned = const {}}) {
  final counts = Map.of(pinned);
  final fixed = manualCuttingRun(orders, counts, limits);
  final space =
      limits.maximum - (fixed.lanes.isEmpty ? limits.extra : fixed.width);
  final groups = <double, List<CutOrder>>{};
  for (final order in orders) {
    if (order.width > 0 && order.width <= space && order.metres > 0) {
      (groups[order.width] ??= []).add(order);
    }
  }
  if (groups.isEmpty) return counts;
  final widths = groups.keys.toList()..sort((a, b) => b.compareTo(a));
  final wanted = <double, int>{};
  var free = space;
  if (widths.length > 1) {
    final units = [for (final width in widths) max(1, (width * 1000).ceil())];
    final common = units.reduce((a, b) => a.gcd(b));
    final step = max(common, (space * 1000 / 4096).ceil());
    final capacity = (space * 1000 / step).floor();
    final weights = [for (final unit in units) (unit / step).ceil()];
    final last = List.filled(capacity + 1, -1);
    final filled = List.filled(capacity + 1, -1.0)..[0] = 0;
    var best = 0;
    for (var i = 0; i < widths.length; i++) {
      final weight = weights[i];
      for (var slot = weight; slot <= capacity; slot++) {
        if (filled[slot - weight] < 0) continue;
        final used = filled[slot - weight] + widths[i];
        if (used > filled[slot] && used <= space + 1e-8) {
          filled[slot] = used;
          last[slot] = i;
          if (used > filled[best]) best = slot;
        }
      }
    }
    while (best > 0) {
      final i = last[best];
      final width = widths[i];
      wanted[width] = (wanted[width] ?? 0) + 1;
      free -= width;
      best -= weights[i];
    }
  }
  for (final width in widths) {
    final extra = max(0, ((free + 1e-9) / width).floor());
    final count = extra + (wanted[width] ?? 0);
    free -= extra * width;
    final group = groups[width]!;
    if (group.length == 1) {
      if (count > 0)
        counts.update(group.first.id, (n) => n + count, ifAbsent: () => count);
      continue;
    }
    for (var lane = 0; lane < count; lane++) {
      // Equal-width lanes go to the order that can run longest with another lane.
      final order = group.reduce((a, b) =>
          a.metres / (1 + (counts[a.id] ?? 0)) >=
                  b.metres / (1 + (counts[b.id] ?? 0))
              ? a
              : b);
      counts.update(order.id, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return counts;
}

/// Compare complete schedules: a very full first pattern can leave a short
/// order's partners with a long, narrow tail. Each pass exhausts at least one
/// order and replans only the remaining linear demand.
List<CuttingRun> planCuttingRuns(List<CutOrder> orders, CuttingLimits limits) {
  final eligible = orders
      .where((o) =>
          o.metres.isFinite &&
          o.metres > 0 &&
          o.width.isFinite &&
          o.width > 0 &&
          o.width + limits.extra <= limits.maximum)
      .toList();
  List<CuttingRun> schedule({required bool anchorDemand}) {
    var remaining = eligible;
    final runs = <CuttingRun>[];
    while (remaining.isNotEmpty) {
      final pinned = <String, int>{};
      if (anchorDemand) {
        final main = remaining
            .reduce((a, b) => a.metres * a.width >= b.metres * b.width ? a : b);
        pinned[main.id] = 1;
      }
      final lanes = fillCuttingLanes(remaining, limits, pinned: pinned);
      final run = manualCuttingRun(remaining, lanes, limits);
      if (run.lanes.isEmpty) break;
      runs.add(run);
      remaining = [
        for (final order in remaining)
          if (order.metres - run.output(order.id) > 1e-7)
            (
              id: order.id,
              width: order.width,
              metres: order.metres - run.output(order.id)
            ),
      ];
    }
    return runs;
  }

  final byWidth = schedule(anchorDemand: false);
  if (eligible.length < 2 || byWidth.length <= 1) return byWidth;
  final byDemand = schedule(anchorDemand: true);
  double total(List<CuttingRun> runs) =>
      runs.fold(0.0, (sum, run) => sum + run.metres);
  double trim(List<CuttingRun> runs) => runs.fold(0.0,
      (sum, run) => sum + max(0.0, limits.minimum - run.width) * run.metres);
  final difference = total(byDemand) - total(byWidth);
  if (difference.abs() <= 1e-7) {
    final trimDifference = trim(byDemand) - trim(byWidth);
    if (trimDifference.abs() <= 1e-7) {
      return byDemand.length < byWidth.length ? byDemand : byWidth;
    }
    return trimDifference < 0 ? byDemand : byWidth;
  }
  return difference < 0 ? byDemand : byWidth;
}
