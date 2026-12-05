import 'dart:math';

/// Widths are expressed in millimetres and lengths in linear metres.
typedef CutOrder = ({String id, double width, double metres});

({double? minimum, double? maximum}) preparationApparatusWidthsMm(
    Map<String, dynamic>? settings) {
  double? read(String key) {
    final value = settings?[key];
    return value is num && value.isFinite ? value.toDouble() : null;
  }

  final minimumM = read('mouth_width_min_m');
  final maximumM = read('mouth_width_max_m');
  if (minimumM == null && maximumM == null) {
    return (minimum: null, maximum: read('mouth_width_mm'));
  }
  if (minimumM != null &&
      maximumM != null &&
      minimumM >= 1000 &&
      maximumM >= minimumM) {
    // The old metre fields accepted raw millimetres. A pair that would
    // otherwise describe a kilometre-wide machine was entered in millimetres.
    return (minimum: minimumM, maximum: maximumM);
  }
  return (
    minimum: minimumM == null ? null : minimumM * 1000,
    maximum: maximumM == null ? null : maximumM * 1000,
  );
}

class CuttingLimits {
  const CuttingLimits(this.minimum, this.maximum, {this.extra = 0});
  final double minimum, maximum, extra;

  static CuttingLimits? fromSettings(
      Map<String, dynamic>? settings, int micron) {
    final (minimum: minimumMm, maximum: maximumMm) =
        preparationApparatusWidthsMm(settings);
    if (minimumMm == null ||
        maximumMm == null ||
        !minimumMm.isFinite ||
        !maximumMm.isFinite ||
        minimumMm <= 0 ||
        maximumMm < minimumMm) {
      return null;
    }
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
    return CuttingLimits(minimumMm, maximumMm, extra: extra);
  }
}

class CuttingRun {
  const CuttingRun(this.lanes, this.width, this.metres, {this.limitingOrderId});
  final Map<String, int> lanes;

  /// Occupied width, including the micron allowance once across the master roll.
  final double width;
  final double metres;
  final String? limitingOrderId;
  double output(String id) => (lanes[id] ?? 0) * metres;
}

CuttingRun manualCuttingRun(
    List<CutOrder> orders, Map<String, int> lanes, CuttingLimits limits) {
  var width = 0.0;
  var metres = double.infinity;
  String? limitingOrderId;
  final used = <String, int>{};
  for (final order in orders) {
    final count = lanes[order.id] ?? 0;
    if (count <= 0) continue;
    used[order.id] = count;
    width += order.width * count;
    final availableMetres = order.metres / count;
    if (availableMetres < metres) {
      metres = availableMetres;
      limitingOrderId = order.id;
    }
  }
  if (used.isEmpty) return const CuttingRun({}, 0, 0);
  return CuttingRun(used, width + limits.extra, metres,
      limitingOrderId: limitingOrderId);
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
      if (count > 0) {
        counts.update(group.first.id, (n) => n + count, ifAbsent: () => count);
      }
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

enum _CutPriority { width, largestOrder, proportional }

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
  List<CuttingRun> schedule(_CutPriority priority) {
    var remaining = eligible;
    final runs = <CuttingRun>[];
    while (remaining.isNotEmpty) {
      final pinned = <String, int>{};
      if (priority == _CutPriority.largestOrder) {
        final main = remaining
            .reduce((a, b) => a.metres * a.width >= b.metres * b.width ? a : b);
        pinned[main.id] = 1;
      } else if (priority == _CutPriority.proportional) {
        // Allocate lanes in proportion to remaining linear demand. Orders
        // with lengths in a 2:1 ratio can finish together in a 2+1 pattern.
        final usable = limits.maximum - limits.extra;
        final minimumLength = remaining.fold(
                0.0, (area, order) => area + order.width * order.metres) /
            usable;
        var space = usable;
        for (final order in remaining) {
          final count =
              min(order.metres / minimumLength, space / order.width).floor();
          if (count > 0) {
            pinned[order.id] = count;
            space -= count * order.width;
          }
        }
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

  final byWidth = schedule(_CutPriority.width);
  if (eligible.length < 2 || byWidth.length <= 1) return byWidth;

  double total(List<CuttingRun> runs) =>
      runs.fold(0.0, (sum, run) => sum + run.metres);
  double trim(List<CuttingRun> runs) => runs.fold(0.0,
      (sum, run) => sum + max(0.0, limits.minimum - run.width) * run.metres);
  var best = byWidth;
  for (final priority in [
    _CutPriority.proportional,
    _CutPriority.largestOrder
  ]) {
    final candidate = schedule(priority);
    final lengthDifference = total(candidate) - total(best);
    final trimDifference = trim(candidate) - trim(best);
    if (lengthDifference < -1e-7 ||
        (lengthDifference.abs() <= 1e-7 &&
            (trimDifference < -1e-7 ||
                (trimDifference.abs() <= 1e-7 &&
                    candidate.length < best.length)))) {
      best = candidate;
    }
  }
  return best;
}
