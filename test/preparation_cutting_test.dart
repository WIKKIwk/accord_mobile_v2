import 'dart:math';

import 'package:accord_mobile_v2/src/features/preparation/logic/preparation_cutting.dart';
import 'package:accord_mobile_v2/src/features/preparation/models/preparation_cutting_work.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('interleaved lanes keep indexed tails, lengths and locks when moved', () {
    const a = (id: 'zakaz-a', width: 750.0, metres: 9000.0);
    const b = (id: 'zakaz-b', width: 900.0, metres: 5000.0);
    const widths = {'zakaz-a': 750.0, 'zakaz-b': 900.0};
    const limits = CuttingLimits(2200, 2530);
    final first = manualCuttingRun([a,b], {a.id: 2, b.id: 1}, limits)
        .editLanes(a, [4000, 5000], widths, locked: {0})!;
    final moved = first.moveLane(0, 2);
    expect(moved.physicalLanes, [a.id, b.id, a.id]);
    expect(moved.locks[a.id], {1});
    expect(moved.laneMetres(a.id), [5000, 4000]);
    expect(moved.output(a.id), 9000);
    expect(moved.metres, first.metres);
    expect(moved.width, first.width);
    final data = preparationCuttingPlanPayload(materialId: 'film',
        micron: 65, run: moved, widths: widths);
    expect(data['lane_order'], [a.id, b.id, a.id]);
    expect((data['variants'] as List).single['lane_index'], 1);
    expect((data['variants'] as List).single['metres_per_lane'], 1000);
    final more = manualCuttingRun([a,b], {a.id: 3, b.id: 1}, limits)
        .restoreLocks(moved, [a,b])!;
    expect(more.physicalLanes, [a.id, b.id, a.id, a.id]);
    expect(more.laneMetres(a.id)[1], 4000);
    expect(moved.moveLane(2, 0).laneMetres(a.id), [4000, 5000]);
    expect(moved.moveLane(2, 0).locks[a.id], {0});
  });

  test('manual 12 micron rolls keep the 14000 m order on four 5000 m rolls', () {
    final limits = CuttingLimits.fromSettings({
      'mouth_width_min_m': 2.2,
      'mouth_width_max_m': 2.53,
      'variant_limit_m': 0,
      'roll_limits': [{'micron': 12, 'max_metres': 5000}],
    }, 12)!;
    const orders = [
      (id: 'zakaz-a', width: 1200.0, metres: 14000.0),
      (id: 'zakaz-b', width: 1200.0, metres: 20000.0),
    ];
    final run = manualCuttingRun(orders, {'zakaz-a': 1, 'zakaz-b': 1}, limits);
    expect(run.variantMetres, 0);
    expect(run.rolls!.count, 4);
    expect(run.rolls!.laneRolls(run.output('zakaz-a')), [
      (first: 1, last: 2, order: 5000.0, astatka: 0.0),
      (first: 3, last: 3, order: 4000.0, astatka: 1000.0),
      (first: 4, last: 4, order: 0.0, astatka: 5000.0),
    ]);
    expect(run.rolls!.laneRolls(run.output('zakaz-b')).single.astatka, 0);
    expect(CuttingRollPlan(16500, 5000).laneRolls(15500).last,
        (first: 4, last: 4, order: 500.0, astatka: 1000.0));
    final payload = preparationCuttingPlanPayload(materialId: 'film',
        micron: 12, run: run, widths: {'zakaz-a': 1200, 'zakaz-b': 1200});
    expect(payload['manual_cut'], true);
    expect(payload['roll_limit_m'], 5000);
    expect((payload['orders'] as List).first['metres'], 14000);
    expect((payload['variants'] as List).single['metres_per_lane'], 6000);
  });

  test('hadavoy drives the web without increasing demand or consuming the variant budget', () {
    const widths = {'A': 735.0};
    const limits = CuttingLimits(2200, 2530, extra: 10);
    const order = (id: 'A', width: 735.0, metres: 38000.0);
    final original = manualCuttingRun([order], {'A': 2}, limits);
    final stock = original.withHadavoy([const CuttingVariant.hadavoy(700, 19000)], widths);
    expect(stock.width, 2180);
    expect(stock.variantMetres, 0);
    expect(limits.allows(stock.width), isFalse);
    final mixed = stock.withHadavoy([
      const CuttingVariant.hadavoy(550, 17000),
      const CuttingVariant.hadavoy(500, 20000),
    ], widths);
    expect(mixed.width, 2530);
    expect(mixed.metres, 20000);
    expect(mixed.overrunMetres, 5000);
    expect(mixed.variantMetres, 3000);
    expect(mixed.output('A'), 38000);
    final edited = mixed.editLanes(order, [18000,19000], widths, locked: {0})!;
    expect(edited.metres, 20000);
    expect(edited.overrunMetres, 6000);
    final restored = edited.withHadavoy([], widths);
    expect(restored.width, 1480);
    expect(restored.metres, 19000);
    expect(restored.overrunMetres, 1000);
    expect(restored.locks['A'], {0});
    final payload = preparationCuttingPlanPayload(materialId: 'film', micron: 60,
        run: mixed, widths: widths);
    expect((payload['orders'] as List).single['metres'], 38000);
    expect((payload['variants'] as List).where((v) => v['hadavoy'] == true).length, 2);
  });

  test('micron caps each physical roll after lane planning', () {
    final settings = {
      'mouth_width_min_m': 2.0,
      'mouth_width_max_m': 2.5,
      'roll_limits': [
        {'micron': 30, 'max_metres': 12000}
      ],
    };
    final limits = CuttingLimits.fromSettings(settings, 30)!;
    final run =
        planCuttingRuns([(id: 'A', width: 2100.0, metres: 30000.0)], limits)
            .single;
    expect(run.rolls!.count, 3);
    expect(run.rolls!.full, 2);
    expect(run.rolls!.tail, 6000);
    expect(run.output('A'), 30000);
    final two =
        planCuttingRuns([(id: 'B', width: 1050.0, metres: 30000.0)], limits)
            .single;
    expect(two.rolls!.count, 2);
    expect(two.rolls!.tail, 3000);
    expect(two.output('B'), 30000);
    expect(CuttingRollPlan(24000, 12000).count, 2);
    expect(CuttingRollPlan(6000, 12000).count, 1);
    expect(CuttingRollPlan(0.3, 0.1).full, 3);
    expect(CuttingRollPlan(0.3, 0.1).tail, 0);
    expect(CuttingLimits.fromSettings(settings, 31)!.rollLimit, 0);
    final mixed = planCuttingOptions(
        [
          (id: 'A', width: 795.0, metres: 30000.0),
          (id: 'B', width: 900.0, metres: 30000.0),
        ],
        limits,
        variantWidths: [795, 900],
        budget: 30000,
        selected: false);
    final proposed = mixed.proposed!.single;
    expect(proposed.rolls!.count, 3);
    expect(proposed.variantMetres, 30000);
    expect(proposed.output('A'), 30000);
    expect(proposed.output('B'), 30000);
  });

  const limits = CuttingLimits(2400, 2520);
  test('partial cut separates unplanned demand from tails on the same lanes', () {
    const order = (id: 'C', width: 850.0, metres: 2000.0);
    const widths = {'A': 750.0, 'B': 800.0, 'C': 850.0};
    const run = CuttingRun({'A': 1, 'B': 1, 'C': 1}, 2400, 2000,
        rollLimit: 1000, variants: [
          CuttingVariant(750, 1, 800, orderId: 'A'),
          CuttingVariant(800, 1, 800, orderId: 'B'),
        ]);
    final equal = run.editLanes(order, [1200], widths, locked: {0})!;
    expect(equal.metres, 1200);
    expect(equal.variants, isEmpty);
    expect(order.metres - equal.output('C'), 800);
    expect(equal.rolls!.tail, 200);
    final shorter = equal.editLanes(order, [1000], widths, locked: {0})!;
    expect(shorter.metres, 1200);
    expect(shorter.variants.single.orderId, 'C');
    expect(shorter.variantMetres, 200);
    expect(shorter.output('C'), 1000);
    final longer = shorter.editLanes(order, [1500], widths, locked: {0})!;
    expect(longer.metres, 1500);
    expect(longer.variantMetres, 600);
    expect(longer.output('A'), 1200);
    expect(longer.output('B'), 1200);
    for (final invalid in [0.0, -1.0, 2001.0, double.nan]) {
      expect(run.editLanes(order, [invalid], widths, locked: {0}), isNull);
    }
  });

  test('changing one frame leaves the other frames and unplanned demand alone', () {
    const order = (id: 'A', width: 505.0, metres: 189000.0);
    const run = CuttingRun({'A': 3}, 1515, 11000);
    const widths = {'A': 505.0};
    final lengths = run.laneMetres('A')..[0] = 12000;
    final edited = run.editLanes(order, lengths, widths, locked: {0})!;
    expect(edited.laneMetres('A'), [12000, 11000, 11000]);
    expect(edited.overrunMetres, 2000);
    expect(order.metres - edited.output('A'), 155000);
    final spread = run.editLanes(order, lengths, widths,
        locked: {0}, distribute: true)!;
    expect(spread.laneMetres('A'), [12000, 88500, 88500]);
    expect(lengths, [12000, 11000, 11000]);
  });

  test('locks are independent, preserve the order cap and survive the API round trip', () {
    const order = (id: 'zakaz-A', width: 575.0, metres: 14500.0);
    const widths = {'zakaz-A': 575.0};
    const run = CuttingRun({'zakaz-A': 4}, 2300, 3625);
    final first = run.editLanes(order, [5000, 3625, 3625, 3625], widths,
        locked: {0}, distribute: true)!;
    expect(first.laneMetres(order.id), [5000, 3167, 3167, 3166]);
    expect(first.overrunMetres, 5500);
    expect(first.output(order.id), 14500);
    expect(first.editLanes(order, [5000, 9500, 3167, 3166], widths,
        locked: {0, 1}, distribute: true), isNull);
    expect(first.editLanes(order, [5000, 4000, 3167, 3166], widths,
        locked: {0, 1}), isNull);
    final second = first.editLanes(order, [5000, 4000, 3167, 3166], widths,
        locked: {0, 1}, distribute: true)!;
    expect(second.laneMetres(order.id), [5000, 4000, 2750, 2750]);
    final unlocked = second.editLanes(order, second.laneMetres(order.id), widths,
        locked: {1})!;
    final next = unlocked.editLanes(order, unlocked.laneMetres(order.id)..[3] = 2500,
        widths, locked: {...unlocked.locks[order.id]!, 3}, distribute: true)!;
    expect(next.laneMetres(order.id), [4000, 4000, 4000, 2500]);
    final raw = preparationCuttingPlanPayload(materialId: 'pe', micron: 55, run: first, widths: widths);
    final plan = PreparationCuttingPlan.fromJson({
      ...raw, 'material_name': 'PE', 'extra_width_mm': 0,
      'orders': [{...(raw['orders'] as List).single as Map, 'code':'0270','title':'Film'}],
    });
    expect(plan.individualLengths[order.id], [5000, 3167, 3167, 3166]);
    expect(plan.plannedOverrunMetres, 5500);
    expect(plan.fullLengthOrders.single.id, order.id);
  });

  test('full filler lanes follow the edited parent without counting as astatka', () {
    const order = (id: 'A', width: 575.0, metres: 10000.0);
    const run = CuttingRun({'A': 4}, 2300, 2500);
    final narrow = run.editLanes(order, [4000, 2500, 2500, 2500], {'A': 575},
        locked: {0}, distribute: true)!;
    final filled = proposeCuttingVariant([order], narrow, limits,
        variantWidths: [200], budget: 10000, allowLonger: true)!;
    expect(filled.output('A'), 10000);
    expect(filled.variantMetres, 10000);
    expect(filled.overrunMetres, 6000);
    expect(filled.locks['A'], {0});
  });

  const a = (id: 'A', width: 795.0, metres: 66000.0);
  test('two adjacent lanes deliver the order with half the parent length', () {
    final run = manualCuttingRun([a], {'A': 2}, limits);
    expect(run.metres, 33000);
    expect(run.output('A'), 66000);
    expect(run.width, 1590);
  });

  test('combines orders and drops the undersized tail', () {
    const b = (id: 'B', width: 900.0, metres: 20000.0);
    final run = planCuttingRuns([a, b], limits).single;
    expect(run.lanes, {'A': 2, 'B': 1});
    expect(run.width, 2490);
    expect(run.metres, 20000);
    expect(run.limitingOrderId, 'B');
    expect(run.output('A'), 40000);
  });

  test('retains pinned lanes and can fill the gap with two smaller orders', () {
    final orders = [
      a,
      (id: 'B', width: 500.0, metres: 33000.0),
      (id: 'C', width: 400.0, metres: 33000.0)
    ];
    expect(fillCuttingLanes(orders, limits, pinned: {'A': 2}),
        {'A': 2, 'B': 1, 'C': 1});
    expect(
        manualCuttingRun(orders, {'A': 4}, limits).width - limits.maximum, 660);
  });

  test('micron allowance is reserved once per parent and uses the saved range',
      () {
    final limits = CuttingLimits.fromSettings({
      'mouth_width_min_m': 2.4,
      'mouth_width_max_m': 2.52,
      'width_rules': [
        {'from_micron': 12, 'to_micron': 13, 'extra_mm': 150}
      ],
    }, 12)!;
    const boundary = (id: 'edge', width: 1125.0, metres: 66000.0);
    final run = planCuttingRuns([boundary], limits).single;
    expect(run.lanes, {'edge': 2});
    expect(run.width, 2400);
    expect(run.metres, 33000);
    expect(planCuttingRuns([a], limits), isEmpty);
    expect(CuttingLimits.fromSettings({'mouth_width_mm': 2520}, 12), isNull);
    expect(planCuttingRuns([(id: 'big', width: 2400.0, metres: 10.0)], limits),
        isEmpty);
  });

  test('2200–2500 mm admits both endpoints and rejects outside layouts', () {
    const range = CuttingLimits(2200, 2500, extra: 10);
    List<CuttingRun> plan(double width) =>
        planCuttingRuns([(id: 'A', width: width, metres: 150000.0)], range);

    expect(plan(505), isEmpty); // Four lanes occupy 2030 mm; five need 2535 mm.
    expect(plan(2190).single.width, 2200);
    expect(plan(2490).single.width, 2500);
    expect(plan(2491), isEmpty);
  });

  test('cutting recovers the millimetres entered in the old metre fields', () {
    final limits = CuttingLimits.fromSettings({
      'mouth_width_min_m': 2200,
      'mouth_width_max_m': 2500,
      'mouth_width_mm': 2500000,
      'width_rules': [
        {'from_micron': 45, 'to_micron': 70, 'extra_mm': 10}
      ],
    }, 60)!;
    final run = planCuttingRuns([a], limits).single;
    expect(limits.minimum, 2200);
    expect(limits.maximum, 2500);
    expect(run.lanes, {'A': 3});
    expect(run.width, 2395);
  });

  test(
      'finishes compatible orders together when a width-only tie takes two setups',
      () {
    final runs = planCuttingRuns([
      (id: 'A', width: 500.0, metres: 1000.0),
      (id: 'B', width: 250.0, metres: 2000.0),
    ], const CuttingLimits(1000, 1000));
    expect(runs.single.lanes, {'A': 1, 'B': 2});
    expect(runs.single.metres, 1000);
  });

  test('plans respect fractional widths without exceeding any order demand',
      () {
    final random = Random(31);
    for (var trial = 0; trial < 60; trial++) {
      final orders = [
        for (var i = 0; i < 5; i++)
          (
            id: '$i',
            width: (20 + random.nextInt(1700)) / 3,
            metres: 1.0 + random.nextInt(66000)
          )
      ];
      final options = planCuttingOptions(orders, limits,
          variantWidths: [], budget: 0, selected: false);
      final runs = options.regular;
      expect(runs.length, lessThanOrEqualTo(orders.length));
      for (final run in runs) {
        expect(run.width, greaterThanOrEqualTo(limits.minimum - 1e-7));
        expect(run.width, lessThanOrEqualTo(limits.maximum + 1e-8));
        expect(run.metres, greaterThan(0));
      }
      final remaining = orders.map((order) =>
          order.metres -
          runs.fold(0.0, (sum, run) => sum + run.output(order.id)));
      expect(remaining.every((metres) => metres >= -1e-6), isTrue);
      expect(options.hasUnplanned, remaining.any((metres) => metres > 1e-6));
    }
  });

  test('manual lanes use full demand per order before any variant offer', () {
    const orders = [
      (id: 'A', width: 795.0, metres: 14000.0),
      (id: 'B', width: 800.0, metres: 9000.0),
    ];
    const range = CuttingLimits(2200, 2500);
    final run = manualCuttingRun(orders, {'A': 2, 'B': 1}, range);
    expect(run.metres, 9000);
    expect(run.width, 2390);
    expect(run.laneMetres('A'), [7000, 7000]);
    expect(run.laneMetres('B'), [9000]);
    expect(run.variants.single.orderId, 'A');
    expect(run.variants.single.lanes, 2);
    expect(run.variants.single.metres, 2000);
    expect(run.variantMetres, 0);
    expect(proposeCuttingVariant(orders, run, range,
        variantWidths: [795, 800], budget: 4000, allowLonger: true), isNull);
    final plan = preparationCuttingPlanPayload(materialId: 'film', micron: 65,
        run: run, widths: {'A': 795, 'B': 800});
    expect(plan['parent_metres'], 9000);
    expect(plan['manual_cut'], true);
    expect((plan['orders'] as List).map((o) => o['metres']), [14000, 9000]);
  });

  test('adding an order preserves only intentional partial cuts and locks', () {
    const orders = [
      (id: 'A', width: 600.0, metres: 2000.0),
      (id: 'B', width: 750.0, metres: 1200.0),
      (id: 'C', width: 800.0, metres: 1500.0),
    ];
    const range = CuttingLimits(2200, 2500);
    final first = manualCuttingRun(orders, {'A': 1, 'B': 1}, range);
    final partial = first.editLanes(orders.first, [1000],
        {'A': 600, 'B': 750}, locked: {0})!;
    final next = manualCuttingRun(orders, {'A': 1, 'B': 1, 'C': 1}, range)
        .restoreLocks(partial, orders)!;
    expect(next.locks['A'], {0});
    expect(next.metres, 1500);
    expect(next.output('A'), 1000);
    expect(next.output('B'), 1200);
    expect(next.output('C'), 1500);
    expect({for (final v in next.variants) v.orderId: v.metres},
        {'A': 500, 'B': 300});
  });

  test('a narrow manual layout can add a full variant lane', () {
    const orders = [(id: 'A', width: 795.0, metres: 14000.0)];
    const range = CuttingLimits(2200, 2500, extra: 10);
    final run = manualCuttingRun(orders, {'A': 2}, range);
    final extra = proposeCuttingVariant(orders, run, range,
        variantWidths: [795], budget: 7000, allowLonger: true)!;
    expect(extra.width, 2395);
    expect(extra.output('A'), 14000);
    expect(extra.variants.single.width, 795);
    expect(extra.variantMetres, 7000);
    expect(
        proposeCuttingVariant(orders, run, range,
            variantWidths: [1000], budget: 40000, allowLonger: true),
        isNull);
  });

  test('automatic mode offers a variant only when the regular plan is narrow',
      () {
    const range = CuttingLimits(2200, 2500);
    const first = (id: 'A', width: 795.0, metres: 7000.0);

    List<CuttingRun>? proposal(CutOrder second, double budget) {
      final orders = [first, second];
      return planCuttingOptions(orders, range,
              variantWidths: orders.map((order) => order.width),
              budget: budget,
              selected: false)
          .proposed;
    }

    const compatible = (id: 'B', width: 800.0, metres: 9000.0);
    expect(proposal(compatible, 40000)!.every((run) => run.variants.isEmpty),
        isTrue);
    const narrowTail = (id: 'B', width: 900.0, metres: 7000.0);
    expect(proposal(narrowTail, 6999), isNull);
    final run = proposal(narrowTail, 7000)!.single;
    expect(run.width, 2490);
    expect(run.output('A'), 7000);
    expect(run.output('B'), 7000);
    expect(run.variantMetres, 7000);
  });
}
