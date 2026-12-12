import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_identity.dart';
import 'package:accord_mobile_v2/src/features/production/logic/order_search.dart';
import 'package:accord_mobile_v2/src/features/production/logic/worker/apparatus_tabs.dart';
import 'package:accord_mobile_v2/src/features/production/logic/worker/completed_orders.dart';
import 'package:accord_mobile_v2/src/features/production/models/production_map_models.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

ProductionMapSaved _saved(String id, {String code = '', String number = ''}) =>
    ProductionMapSaved(
      map: ProductionMapDefinition(
        id: id,
        code: code,
        orderNumber: number,
        productCode: 'paper',
        title: 'Roll',
        customerName: 'Map customer',
        nodes: const [],
        edges: const [],
      ),
      program: ProductionMapProgram(
        mapId: id,
        productCode: 'paper',
        operations: const [],
      ),
    );

void main() {
  const cutter = AdminApparatus(id: 'cut', name: 'Cutter');
  const printer = AdminApparatus(id: 'print', name: 'Printer');

  test('assignment priority moves only the first matching apparatus', () {
    const catalog = [cutter, printer];
    final tabs = workerWatchTabs(
      apparatus: catalog,
      assignedApparatus: ['unknown', ' print ', 'cut'],
      includeOrders: true,
    );
    expect(tabs.first.isOrders, isTrue);
    expect(tabs[1].apparatus, same(printer));
    expect(tabs[2].isCompleted, isTrue);
    expect(tabs.last.apparatus, same(cutter));
    expect(catalog.first, same(cutter));
  });

  test('no available apparatus still leaves the completed tab', () {
    final tabs = workerWatchTabs(
      apparatus: const [],
      assignedApparatus: const [],
      includeOrders: false,
    );
    expect(tabs.single.isCompleted, isTrue);
  });

  test('history keeps one entry for each assigned producing apparatus', () {
    final order = _saved('zakaz-12');
    final history = workerCompletedOrders(
      orders: [order, _saved('frozen')],
      completedOrders: [
        for (final id in ['cut', 'cut', 'print', 'other'])
          AdminCompletedQueueOrder(
            apparatus: id,
            orderId: 'zakaz-12',
            completedAtUnix: 1,
          ),
        const AdminCompletedQueueOrder(
          apparatus: 'cut',
          orderId: 'frozen',
          completedAtUnix: 2,
        ),
      ],
      apparatus: const [printer, cutter],
      assignedApparatus: const ['cut', ' print '],
      orderControlsByOrderId: const {'frozen': AdminOrderControlState.frozen},
      orderStatusesByOrderId: const {},
      query: '',
    );
    expect(history.map((row) => row.apparatusId), ['cut', 'print']);
    expect(history.first.order, same(order));
  });

  test('display code prefers explicit numbers and keeps opaque IDs hidden', () {
    expect(
        openedOrderDisplayCode(_saved('zakaz-1', code: 'C', number: '2').map),
        'C');
    expect(openedOrderDisplayCode(_saved('zakaz-1', number: '2').map), '2');
    expect(openedOrderDisplayCode(_saved('zakaz-1').map), '1');
    expect(openedOrderDisplayCode(_saved('internal').map), isEmpty);
  });

  test('search uses the current snapshot customer before the map fallback', () {
    final order = _saved('zakaz-12');
    final orders = [order];
    List<ProductionMapSaved> find(String query) => filterProductionOrders(
          orders: orders,
          query: query,
          customerNameByMapId: const {'zakaz-12': 'Live customer'},
        );
    expect(find('  LIVE '), [order]);
    expect(find('Map customer'), isEmpty);
    expect(find('  '), same(orders));
    expect(find('12'), [order]);
  });
}
