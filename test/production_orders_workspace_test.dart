import 'package:accord_mobile_v2/src/features/production/logic/production_orders_workspace.dart';
import 'package:accord_mobile_v2/src/features/production/presentation/orders/production_orders_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('route presets keep worker QR data and task modes separate', () {
    const queue = ProductionOrdersScreen.workerQueue(
      initialWorkerQrPayload: 'wip-33',
    );
    expect(queue.readOnly, isTrue);
    expect(queue.workerMode, isTrue);
    expect(queue.supplyViewerMode, isFalse);
    expect(queue.initialWorkerQrPayload, 'wip-33');
    const screens = [
      ProductionOrdersScreen.supplySequence(),
      ProductionOrdersScreen.qolipTasks(),
      ProductionOrdersScreen.materialTasks(),
    ];
    for (final screen in screens) {
      expect(screen.readOnly, isTrue);
      expect(screen.supplyViewerMode, isTrue);
      expect(screen.workerMode, isFalse);
    }
    expect(screens.map((s) => s.qolipTasksMode), [false, true, false]);
    expect(screens.map((s) => s.materialTasksMode), [false, false, true]);
    expect(const ProductionOrdersScreen().readOnly, isFalse);
  });

  ProductionOrdersWorkspace select({
    UserRole? role,
    bool testMode = false,
    bool supplyViewer = true,
    bool taskList = false,
    bool queueLoader = false,
    bool taskLoader = false,
  }) =>
      productionOrdersWorkspace(
        role: role,
        testMode: testMode,
        supplyViewer: supplyViewer,
        taskList: taskList,
        hasQueueLoader: queueLoader,
        hasTaskLoader: taskLoader,
      );

  test('only the preparation viewer uses the dedicated preparation list', () {
    for (final role in [null, ...UserRole.values]) {
      expect(
        select(role: role),
        role == UserRole.tayyorlovMasteri
            ? ProductionOrdersWorkspace.preparation
            : ProductionOrdersWorkspace.orders,
      );
    }
    expect(
      select(role: UserRole.tayyorlovMasteri, supplyViewer: false),
      ProductionOrdersWorkspace.orders,
    );
  });

  test('dedicated tasks take precedence except for legacy queue loaders', () {
    expect(
      select(taskList: true, role: UserRole.tayyorlovMasteri),
      ProductionOrdersWorkspace.supplyTasks,
    );
    expect(select(taskList: true, queueLoader: true),
        ProductionOrdersWorkspace.orders);
    expect(select(taskList: true, queueLoader: true, taskLoader: true),
        ProductionOrdersWorkspace.supplyTasks);
  });

  test('training sessions keep their original production workspace', () {
    for (final tasks in [true, false]) {
      expect(
        select(
            role: UserRole.tayyorlovMasteri, taskList: tasks, testMode: true),
        ProductionOrdersWorkspace.orders,
      );
    }
  });
}
