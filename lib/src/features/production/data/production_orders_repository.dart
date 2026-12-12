import '../../../core/api/mobile_api.dart';
import '../../shared/models/app_models.dart';
import '../logic/order_lifecycle.dart';
import '../models/production_map_models.dart';

class ProductionOrdersAndApparatus {
  const ProductionOrdersAndApparatus({
    required this.orders,
    required this.apparatus,
  });
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatus;
}

Future<List<AdminCompletedQueueOrder>> loadCompletedProductionOrders() async {
  final productionOrders =
      await MobileApi.instance.adminCompletedProductionMapOrders();
  List<AdminCompletedQueueOrder> trainingOrders = const [];
  try {
    trainingOrders =
        await MobileApi.instance.adminTrainingCompletedProductionMapOrders();
  } catch (_) {
    // Training is an optional overlay; production completed orders remain
    // available when the training workspace is unavailable.
  }
  return mergeCompletedOrders(productionOrders, trainingOrders);
}

List<AdminCompletedQueueOrder> mergeCompletedOrders(
  List<AdminCompletedQueueOrder> productionOrders,
  List<AdminCompletedQueueOrder> trainingOrders,
) {
  final seenExecutions = <(String, String)>{};
  return [
    for (final order in [...productionOrders, ...trainingOrders])
      if (order.orderId.trim().isNotEmpty &&
          seenExecutions.add((order.orderId.trim(), order.apparatus.trim())))
        order,
  ];
}

Future<ProductionOrdersAndApparatus> loadProductionOrdersAndApparatus() async {
  final results = await Future.wait([
    MobileApi.instance.adminProductionMaps(),
    MobileApi.instance.adminApparatus(limit: 200),
  ]);
  final maps = results[0] as List<ProductionMapSaved>;
  final apparatus = results[1] as List<AdminApparatus>;
  return ProductionOrdersAndApparatus(
    orders: productionOrdersFromMaps(maps),
    apparatus: apparatus,
  );
}
