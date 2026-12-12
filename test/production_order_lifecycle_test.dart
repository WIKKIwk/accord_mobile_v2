import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/data/production_orders_repository.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_lifecycle.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_sync.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:flutter_test/flutter_test.dart';

ProductionMapSaved _order(String id) => ProductionMapSaved(
      map: ProductionMapDefinition(
        id: id,
        productCode: 'P',
        title: 'Test',
        nodes: const [],
        edges: const [],
      ),
      program: ProductionMapProgram(
        mapId: id,
        productCode: 'P',
        operations: const [],
      ),
    );

void main() {
  test('includes real and training orders but skips map templates', () {
    final orders = productionOrdersFromMaps([
      _order('template-1'),
      _order('zakaz-1'),
      _order('training-zakaz-2'),
    ]);
    expect(orders.map((item) => item.map.id), ['zakaz-1', 'training-zakaz-2']);
  });

  test('persisted lifecycle status overrides missing stage data', () {
    final orders = activeProductionOrders(
      orders: [
        _order('a'),
        _order('b'),
        _order('c'),
        _order('d'),
        _order('legacy'),
      ],
      orderStatusesByOrderId: const {
        'a': AdminProductionOrderStatusDetail(lifecycleStatus: ' CLOSED '),
        'b': AdminProductionOrderStatusDetail(lifecycleStatus: 'cancelled'),
        'c': AdminProductionOrderStatusDetail(
          lifecycleStatus: 'production_completed',
        ),
        'd': AdminProductionOrderStatusDetail(lifecycleStatus: 'started'),
      },
      queueStatesByApparatus: const {},
    );
    expect(orders.map((item) => item.map.id), ['d', 'legacy']);
  });

  test('deduplicates per apparatus, preferring the production record', () {
    AdminCompletedQueueOrder row(String id, String apparatus, int time) =>
        AdminCompletedQueueOrder(
          orderId: id,
          apparatus: apparatus,
          completedAtUnix: time,
        );
    final completed = mergeCompletedOrders(
      [row('A', 'cut', 1), row('  ', 'cut', 2)],
      [row(' A ', 'cut ', 3), row('A', 'print', 4), row('B', 'cut', 5)],
    );
    expect(completed.map((row) => row.completedAtUnix), [1, 4, 5]);
  });

  test('rejects retired epochs and accepts a reset counter on a new epoch', () {
    CanonicalSnapshotDecision decide(String epoch) => canonicalSnapshotDecision(
          incomingRevision: 1,
          lastAppliedRevision: 10,
          incomingEpoch: epoch,
          lastAppliedEpoch: 'current',
          retiredEpochs: const {'old'},
        );
    expect(decide('old'), CanonicalSnapshotDecision.ignoreStale);
    expect(decide('current'), CanonicalSnapshotDecision.ignoreStale);
    expect(decide('new'), CanonicalSnapshotDecision.apply);
  });
}
