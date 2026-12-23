import 'dart:math';

/// Widths are expressed in millimetres and lengths in linear metres.
typedef CutOrder = ({String id, double width, double metres});

double preparationVariantLimit(Map<String, dynamic>? settings) {
  final value = settings?['variant_limit_m'];
  return value is num && value.isFinite && value > 0 ? value.toDouble() : 0;
}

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

/// A single layout stays one queue item. Split only its linear web length,
/// after lane allocation and variant placement, without expanding large lists.
class CuttingRollPlan {
  // Match the six decimal places used for ERP quantities. Integer division
  // avoids a phantom tail when e.g. 0.3 m is divided into 0.1 m rolls.
  factory CuttingRollPlan(double metres, double limit) {
    const scale = 1000000;
    final total = (metres * scale).round();
    final capacity = (limit * scale).round();
    return CuttingRollPlan._(limit, total ~/ capacity, (total % capacity) / scale);
  }

  const CuttingRollPlan._(this.limit, this.full, this.tail);

  final double limit, tail;
  final int full;
  int get count => full + (tail > 0 ? 1 : 0);
  double get next => full > 0 ? limit : tail;

  // Equal consecutive rolls share a row, even for very large orders.
  Iterable<({int first, int last, double order, double astatka})>
      laneRolls(double target) sync* {
    const scale = 1000000;
    final capacity = (limit * scale).round();
    final units = (target * scale).round();
    final whole = min(full, units ~/ capacity);
    if (whole > 0) {
      yield (first: 1, last: whole, order: limit, astatka: 0.0);
    }
    var done = whole;
    final part = units % capacity;
    if (whole < full && part > 0) {
      done++;
      yield (first: done, last: done, order: part / scale,
          astatka: (capacity - part) / scale);
    }
    if (done < full) {
      yield (first: done + 1, last: full, order: 0.0, astatka: limit);
    }
    if (tail > 0) {
      final length = (tail * scale).round();
      final used = (units - full * capacity).clamp(0, length);
      yield (first: count, last: count, order: used / scale,
          astatka: (length - used) / scale);
    }
  }

  String laneDetails(double target, String Function(double) number) =>
      laneRolls(target).map((row) {
        final index = row.first == row.last ? '${row.first}' : '${row.first}–${row.last}';
        return '$index-rulon · Buyurtmaga ${number(row.order)} m · Astatka ${number(row.astatka)} m';
      }).join('\n');

  String label(String Function(double) number) {
    if (count == 1) return '1 ta rulon · ${number(next)} m';
    final parts = [
      if (full > 0) '$full × ${number(limit)} m',
      if (tail > 0) '${number(tail)} m',
    ];
    return '$count ta rulon · ${parts.join(' + ')}';
  }
}

class CuttingLimits {
  const CuttingLimits(this.minimum, this.maximum,
      {this.extra = 0, this.rollLimit});
  // Null means the server did not provide the setting. Zero is an unmatched micron.
  final double? rollLimit;
  final double minimum, maximum, extra;

  bool allows(double width) =>
      width >= minimum - 1e-7 && width <= maximum + 1e-7;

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
    final table = settings?['roll_limits'] as List?;
    double? limit = table == null ? null : 0;
    for (final row in table ?? const []) {
      if (row is Map && row['micron'] == micron) {
        final value = row['max_metres'];
        if (value is! num || !value.isFinite || value < 0.000001) return null;
        limit = value.toDouble();
        break;
      }
    }
    return CuttingLimits(minimumMm, maximumMm, extra: extra, rollLimit: limit);
  }
}

class CuttingRun {
  const CuttingRun(this.lanes, this.width, this.metres,
      {this.limitingOrderId, this.variants = const [], this.rollLimit, this.manualCut = false,
      this.locks = const {}, this.laneOrder = const []});
  final List<String> laneOrder;
  final bool manualCut;
  final Map<String, Set<int>> locks;
  Iterable<String> get editedOrders => locks.keys;
  final double? rollLimit;
  CuttingRollPlan? get rolls => (rollLimit ?? 0) > 0 && metres > 0
      ? CuttingRollPlan(metres, rollLimit!)
      : null;
  final Map<String, int> lanes;

  /// Occupied width, including the micron allowance once across the master roll.
  final double width;
  final double metres;
  final String? limitingOrderId;
  final List<CuttingVariant> variants;

  double output(String id) => variants
      .where((variant) => variant.orderId == id)
      .fold((lanes[id] ?? 0) * metres, (sum, variant) => sum - variant.total);

  Iterable<CuttingVariant> get hadavoy => variants.where((v) => v.hadavoy);
  bool get hasEdits => locks.isNotEmpty || hadavoy.isNotEmpty;
  double get hadavoyWidth => hadavoy.fold(0.0, (sum, v) => sum + v.width);

  // Manual order remainders belong to their rolls. Stock and filler rules stay separate.
  double get variantMetres => variants
      .where((v) => !manualCut || v.orderId == null)
      .fold(0.0, (sum, v) =>
      sum + (v.hadavoy ? metres - v.metres : v.total));

  double get overrunMetres => variants.where((v) => v.orderId != null || v.hadavoy)
      .fold(0.0, (sum, v) => sum + (v.hadavoy ? metres - v.metres : v.total));

  // Order occurrences are indexed left to right. @N addresses stock only,
  // so adding an order tail never changes a Hadavoy lane's identity.
  List<String> get physicalLanes {
    final stock = variants.where((v) => v.orderId == null)
        .fold(0, (total, v) => total + v.lanes);
    final left = {
      for (final id in lanes.keys.toList()..sort()) id: lanes[id]!,
      for (var i = 0; i < stock; i++) '@$i': 1,
    };
    final result = <String>[];
    for (final id in laneOrder) {
      if ((left[id] ?? 0) == 0) continue;
      left[id] = left[id]! - 1;
      result.add(id);
    }
    for (final entry in left.entries) {
      result.addAll(List.filled(entry.value, entry.key));
    }
    return result;
  }

  CuttingRun moveLane(int from, int to) {
    if (from == to) return this;
    final order = physicalLanes;
    final id = order[from];
    int occurrence(int position) => order.take(position).where((s) => s == id).length;
    final oldIndex = occurrence(from);
    order.insert(to, order.removeAt(from));
    final newIndex = occurrence(to);
    int moved(int i) {
      if (i == oldIndex) return newIndex;
      if (i > oldIndex && i <= newIndex) return i - 1;
      if (i < oldIndex && i >= newIndex) return i + 1;
      return i;
    }

    return CuttingRun(lanes, width, metres, manualCut: manualCut,
        limitingOrderId: limitingOrderId, rollLimit: rollLimit, laneOrder: order,
        locks: {
          ...locks,
          if (locks[id] case final fixed?) id: fixed.map(moved).toSet(),
        },
        variants: [
          for (final v in variants)
            if (v.orderId == id && v.laneIndex != null)
              CuttingVariant(v.width, v.lanes, v.metres, orderId: id,
                  laneIndex: moved(v.laneIndex!))
            else v,
        ]);
  }

  CuttingRun withHadavoy(List<CuttingVariant> stock, Map<String, double> widths) =>
      _withLengths(const {}, widths, locks, stock: stock);

  List<double> laneMetres(String id) {
    final lengths = List.filled(lanes[id]!, metres);
    for (final v in variants.where((v) => v.orderId == id)) {
      if (v.laneIndex case final i?) {
        lengths[i] -= v.metres;
      } else {
        lengths.fillRange(0, lengths.length, metres - v.metres);
      }
    }
    return lengths;
  }

  // Use whole metres when possible. Assign the rounding remainder from the
  // left so independent edits never increase the total.
  static bool _spread(List<double> values, Set<int> fixed, double target) {
    final free = [for (var i = 0; i < values.length; i++) if (!fixed.contains(i)) i];
    final left = fixed.fold(target, (sum, i) => sum - values[i]);
    if (free.isEmpty) return left >= -1e-7;
    if (left <= 0) return false;
    final scale = left >= free.length && left == left.roundToDouble() ? 1 : 1000000;
    final units = (left * scale).round();
    if (units < free.length) return false;
    for (final (n, i) in free.indexed) {
      values[i] = (units ~/ free.length + (n < units % free.length ? 1 : 0)) / scale;
    }
    return true;
  }

  CuttingRun? editLanes(CutOrder order, List<double> lengths,
      Map<String, double> widths,
      {required Set<int> locked, bool distribute = false}) {
    final id = order.id;
    if (lengths.length != lanes[id] ||
        lengths.isEmpty ||
        locked.any((i) => i < 0 || i >= lengths.length) ||
        lengths.any((m) => !m.isFinite || m <= 0 || m > order.metres)) {
      return null;
    }
    final values = List.of(lengths);
    if (distribute && !_spread(values, locked, order.metres)) {
      return null;
    }
    if (values.reduce((a, b) => a + b) > order.metres + 1e-7) return null;
    return _withLengths({id: values}, widths, {...locks, id: Set.of(locked)});
  }

  CuttingRun? restoreLocks(CuttingRun previous, List<CutOrder> orders) {
    final lengths = <String, List<double>>{};
    final kept = <String, Set<int>>{};
    for (final order in orders) {
      final id = order.id;
      final count = lanes[id];
      if (count == null || !previous.locks.containsKey(id)) continue;
      final old = previous.laneMetres(id);
      final fixed = previous.locks[id]!.where((i) => i < count).toSet();
      final values = List.generate(count, (i) => i < old.length ? old[i] : 0.0);
      if (old.length != count && !_spread(values, fixed, order.metres)) {
        return null;
      }
      lengths[id] = values;
      kept[id] = fixed;
    }
    if (kept.isEmpty && previous.hadavoy.isEmpty && previous.laneOrder.isEmpty) return this;
    return _withLengths(lengths, {for (final o in orders) o.id: o.width}, kept,
        stock: previous.hadavoy.toList(), previousOrder: previous.laneOrder);
  }

  CuttingRun _withLengths(Map<String, List<double>> changes,
      Map<String, double> widths, Map<String, Set<int>> fixed,
      {List<CuttingVariant>? stock, List<String>? previousOrder}) {
    final lengths = {for (final id in lanes.keys) id: changes[id] ?? laneMetres(id)};
    final stockLanes = stock ?? hadavoy.toList();
    final order = previousOrder ?? laneOrder;
    final nextStock = <String, String>{};
    if (order.isNotEmpty && previousOrder == null) {
      final fillers = variants.where((v) => v.orderId == null && !v.hadavoy)
          .fold(0, (n, v) => n + v.lanes);
      var old = 0, filler = 0, h = 0;
      for (final v in variants.where((v) => v.orderId == null)) {
        if (v.hadavoy) {
          final index = stockLanes.length == hadavoy.length ? h : stockLanes.indexOf(v);
          if (index >= 0) nextStock['@$old'] = '@${fillers + index}';
          h++;
          old++;
        } else {
          for (var i = 0; i < v.lanes; i++) {
            nextStock['@${old++}'] = '@${filler++}';
          }
        }
      }
    }
    final parent = stockLanes.fold(lengths.values.expand((v) => v).reduce(max),
        (m, lane) => max(m, lane.metres));
    final occupied = stockLanes.fold(width - hadavoyWidth, (w, lane) => w + lane.width);
    final tails = <CuttingVariant>[
      for (final v in variants)
        if (v.orderId == null && !v.hadavoy) CuttingVariant(v.width, v.lanes, parent),
      ...stockLanes,
    ];
    for (final entry in lengths.entries) {
      final id = entry.key;
      final values = entry.value;
      final uniform = values.every((m) => m == values.first);
      for (final (i, m) in values.indexed) {
        if (parent - m > 1e-7) {
          tails.add(CuttingVariant(widths[id]!, uniform ? values.length : 1,
              parent - m, orderId: id, laneIndex: uniform ? null : i));
        }
        if (uniform) break;
      }
    }
    return CuttingRun(lanes, occupied, parent,
        laneOrder: previousOrder ?? [
          for (final id in order)
            if (!id.startsWith('@')) id
            else if (nextStock[id] case final key?) key,
        ],
        manualCut: manualCut, rollLimit: rollLimit, locks: fixed, variants: tails);
  }
}

class CuttingVariant {
  const CuttingVariant(this.width, this.lanes, this.metres, {this.orderId, this.laneIndex})
      : hadavoy = false;
  const CuttingVariant.hadavoy(this.width, this.metres)
      : hadavoy = true, lanes = 1, orderId = null, laneIndex = null;
  final bool hadavoy;
  final int? laneIndex;

  final double width;
  final int lanes;
  final double metres;
  final String? orderId;

  double get total => metres * lanes;
}

Map<String, Object?> preparationCuttingPlanPayload({
  required String materialId,
  bool mixedMaterials = false,
  required int micron,
  required CuttingRun run,
  required Map<String, double> widths,
  String? formulaId,
}) =>
    {
      'material_id': materialId,
      if (run.laneOrder.isNotEmpty && run.physicalLanes.length > 1)
        'lane_order': run.physicalLanes,
      if (run.manualCut) 'manual_cut': true,
      if (mixedMaterials) 'mixed_materials': true,
      'micron': micron,
      'width_mm': run.width,
      'parent_metres': run.metres,
      if (run.rollLimit != null) 'roll_limit_m': run.rollLimit,
      'orders': [
        for (final id in run.lanes.keys.toList()..sort())
          {
            'order_id': id,
            'width_mm': widths[id]!,
            'lanes': run.lanes[id],
            'metres': run.output(id),
          },
      ],
      'variants': [
        for (final variant in run.variants)
          {
            'order_id': variant.orderId,
            if (variant.hadavoy) 'hadavoy': true,
            if (variant.laneIndex != null) 'lane_index': variant.laneIndex,
            'width_mm': variant.width,
            'lanes': variant.lanes,
            'metres_per_lane': variant.metres,
          },
      ],
      if (formulaId != null) 'formula_variant_id': formulaId,
    };

/// Manual cuts reserve each order's remaining demand across its own lanes.
CuttingRun manualCuttingRun(
    List<CutOrder> orders, Map<String, int> lanes, CuttingLimits limits) {
  final active = orders.where((order) => (lanes[order.id] ?? 0) > 0);
  final used = <String, int>{};
  var width = 0.0;
  var parent = 0.0;
  for (final order in active) {
    final count = lanes[order.id]!;
    used[order.id] = count;
    width += order.width * count;
    parent = max(parent, order.metres / count);
  }
  if (used.isEmpty) return const CuttingRun({}, 0, 0);
  return CuttingRun(used, width + limits.extra, parent,
      manualCut: true,
      variants: _orderTails(active, used, parent), rollLimit: limits.rollLimit);
}

List<CuttingVariant> _orderTails(
    Iterable<CutOrder> active, Map<String, int> lanes, double parent) {
  final tails = <CuttingVariant>[];
  for (final order in active) {
    final count = lanes[order.id]!;
    final tail = parent - order.metres / count;
    if (tail > 1e-7) {
      tails.add(CuttingVariant(order.width, count, tail, orderId: order.id));
    }
  }
  return tails;
}

// Automatic layouts stop at the first completed order and replan the rest.
CuttingRun _commonLengthRun(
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
      limitingOrderId: limitingOrderId, rollLimit: limits.rollLimit);
}

// Pack unbounded lane widths into the available web. Divide by their common
// unit for an exact knapsack on ordinary order sizes. For high-precision
// dimensions round bins conservatively and fill the actual residual below.
Map<String, int> fillCuttingLanes(List<CutOrder> orders, CuttingLimits limits,
    {Map<String, int> pinned = const {}, double reservedWidth = 0}) {
  final counts = Map.of(pinned);
  final fixed = _commonLengthRun(orders, counts, limits);
  final space =
      limits.maximum - reservedWidth - (fixed.lanes.isEmpty ? limits.extra : fixed.width);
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

List<CuttingRun> planCuttingRuns(List<CutOrder> orders, CuttingLimits limits) =>
    _draftCuttingLayouts(orders, limits)
        .where((run) => limits.allows(run.width))
        .toList();

({
  List<CuttingRun> regular,
  List<CuttingRun>? proposed,
  bool hasUnplanned,
}) planCuttingOptions(
  List<CutOrder> orders,
  CuttingLimits limits, {
  required Iterable<double> variantWidths,
  required double budget,
  required bool selected,
}) {
  // A draft may be too narrow. Keep it for variant fitting only.
  final drafts = _draftCuttingLayouts(orders, limits);
  final regular = drafts.where((run) => limits.allows(run.width)).toList();
  final proposed = _planCuttingVariants(orders, limits, drafts,
      variantWidths: variantWidths, budget: budget, selected: selected);
  return (
    regular: regular,
    proposed:
        proposed.every((run) => limits.allows(run.width)) ? proposed : null,
    hasUnplanned: regular.length < drafts.length ||
        orders.any((order) => order.width + limits.extra > limits.maximum),
  );
}

/// Compare complete schedules: a very full first pattern can leave a short
/// order's partners with a long, narrow tail. Each pass exhausts at least one
/// order and replans only the remaining linear demand.
List<CuttingRun> _draftCuttingLayouts(
    List<CutOrder> orders, CuttingLimits limits) {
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
      final run = _commonLengthRun(remaining, lanes, limits);
      if (run.lanes.isEmpty) break;
      runs.add(run);
      remaining = _remainingOrders(remaining, run);
    }
    return runs;
  }

  final byWidth = schedule(_CutPriority.width);
  if (eligible.length < 2 || byWidth.length <= 1) return byWidth;

  double total(List<CuttingRun> runs) =>
      runs.fold(0.0, (sum, run) => sum + run.metres);
  double unplannedMetres(List<CuttingRun> runs) =>
      runs.where((run) => !limits.allows(run.width)).fold(
          0.0,
          (sum, run) =>
              sum +
              run.lanes.values.fold(0, (count, lanes) => count + lanes) *
                  run.metres);
  var best = byWidth;
  for (final priority in [
    _CutPriority.proportional,
    _CutPriority.largestOrder
  ]) {
    final candidate = schedule(priority);
    final unplannedDifference =
        unplannedMetres(candidate) - unplannedMetres(best);
    if (unplannedDifference.abs() > 1e-7) {
      if (unplannedDifference < 0) best = candidate;
      continue;
    }
    final lengthDifference = total(candidate) - total(best);
    if (lengthDifference < -1e-7 ||
        (lengthDifference.abs() <= 1e-7 && candidate.length < best.length)) {
      best = candidate;
    }
  }
  return best;
}

List<CutOrder> _remainingOrders(List<CutOrder> orders, CuttingRun run) => [
      for (final order in orders)
        if (order.metres - run.output(order.id) > 1e-7)
          (
            id: order.id,
            width: order.width,
            metres: order.metres - run.output(order.id)
          ),
    ];

/// Offer a variant for an existing layout. Any order lane that finishes before
/// the parent roll stops switches to a separate variant bobbin at that point.
CuttingRun? proposeCuttingVariant(
  List<CutOrder> orders,
  CuttingRun run,
  CuttingLimits limits, {
  required Iterable<double> variantWidths,
  required double budget,
  required bool allowLonger,
}) {
  if (budget <= 0 || run.lanes.isEmpty || run.width > limits.maximum + 1e-7) {
    return null;
  }
  final active = orders.where((order) => run.lanes.containsKey(order.id));
  final longest = active.fold(
      run.metres, (m, order) => max(m, order.metres / run.lanes[order.id]!));
  final extraLanes = _variantLanes(run, limits, variantWidths);
  if (extraLanes == null) return null;
  final width = extraLanes.entries
      .fold(run.width, (sum, lane) => sum + lane.key * lane.value);
  if (!limits.allows(width)) return null;
  if (run.manualCut || run.hasEdits || run.variants.isNotEmpty) {
    if (extraLanes.isEmpty) return null;
    final filled = CuttingRun(run.lanes, width, run.metres,
        laneOrder: run.laneOrder,
        manualCut: run.manualCut,
        locks: run.locks,
        rollLimit: run.rollLimit,
        variants: [
          ...run.variants,
          for (final lane in extraLanes.entries)
            CuttingVariant(lane.key, lane.value, run.metres),
        ]);
    return filled.variantMetres <= budget + 1e-7 ? filled : null;
  }

  for (final metres in [
    if (allowLonger && longest - run.metres > 1e-7) longest,
    run.metres,
  ]) {
    final variants = [
      for (final lane in extraLanes.entries)
        CuttingVariant(lane.key, lane.value, metres),
      ..._orderTails(active, run.lanes, metres),
    ];
    final candidate = CuttingRun(run.lanes, width, metres,
        variants: variants, rollLimit: limits.rollLimit);
    if (variants.isNotEmpty && candidate.variantMetres <= budget + 1e-7) {
      return candidate;
    }
  }
  return null;
}

Map<double, int>? _variantLanes(
    CuttingRun run, CuttingLimits limits, Iterable<double> variantWidths) {
  final shortage = limits.minimum - run.width;
  if (shortage <= 1e-7) return {};
  final space = limits.maximum - run.width;
  final widths = variantWidths
      .where((width) => width.isFinite && width > 0 && width <= space)
      .toSet()
      .toList()
    ..sort();
  Map<double, int>? best;
  var bestCount = double.infinity;
  for (final width in widths) {
    final count = ((shortage - 1e-7) / width).ceil();
    if (count < bestCount && count * width <= space + 1e-7) {
      best = {width: count};
      bestCount = count.toDouble();
    }
  }
  if (bestCount == 1) return best;

  final candidates = [
    for (var i = 0; i < widths.length; i++)
      (id: '$i', width: widths[i], metres: run.metres),
  ];
  final lanes = fillCuttingLanes(candidates, CuttingLimits(shortage, space));
  var filled = candidates.fold(
      0.0, (sum, order) => sum + (lanes[order.id] ?? 0) * order.width);
  if (filled + 1e-7 < shortage) return best;
  final mixed = <double, int>{};
  var count = 0;
  for (final order in candidates) {
    final removable =
        max(0, ((filled - shortage + 1e-7) / order.width).floor());
    final kept = max(0, (lanes[order.id] ?? 0) - removable);
    filled -= ((lanes[order.id] ?? 0) - kept) * order.width;
    if (kept > 0) mixed[order.width] = kept;
    count += kept;
  }
  return count < bestCount ? mixed : best;
}

/// Keep a complete variant-free automatic plan whenever it fits the width
/// range. Otherwise propose a separate plan within the shared metre budget.
List<CuttingRun> _planCuttingVariants(
  List<CutOrder> orders,
  CuttingLimits limits,
  List<CuttingRun> baseline, {
  required Iterable<double> variantWidths,
  required double budget,
  required bool selected,
}) {
  bool narrow(CuttingRun run) => run.width < limits.minimum - 1e-7;
  if (budget <= 0 || (!selected && !baseline.any(narrow))) return baseline;

  var remaining = orders;
  var pending = baseline;
  final result = <CuttingRun>[];
  var index = 0;
  while (index < pending.length) {
    final regular = pending[index++];
    final narrowTail = pending.skip(index).any(narrow);
    final proposal = proposeCuttingVariant(remaining, regular, limits,
        variantWidths: variantWidths,
        budget: budget,
        allowLonger: selected || narrowTail);
    if (proposal == null) {
      result.add(regular);
      remaining = _remainingOrders(remaining, regular);
      continue;
    }
    var accepted = proposal;
    if (proposal.metres > regular.metres + 1e-7) {
      final tail =
          _draftCuttingLayouts(_remainingOrders(remaining, proposal), limits);
      if (selected || !tail.any(narrow)) {
        pending = tail;
        index = 0;
      } else {
        // Keep the shorter run if extending it still leaves a narrow tail.
        accepted = proposeCuttingVariant(remaining, regular, limits,
                variantWidths: variantWidths,
                budget: budget,
                allowLonger: false) ??
            regular;
      }
    }
    result.add(accepted);
    remaining = _remainingOrders(remaining, accepted);
    budget = max(0.0, budget - accepted.variantMetres);
  }
  return result;
}
