import '../../../core/api/mobile_api.dart';
import '../../shared/models/app_models.dart';
import '../logic/opening_wip.dart';
import '../logic/order_lifecycle.dart';
import '../models/production_map_models.dart';

class OpeningWipPageData {
  const OpeningWipPageData({
    required this.orders,
    required this.apparatus,
    required this.queueSnapshot,
  });
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatus;
  final AdminApparatusQueueSnapshot queueSnapshot;
}

Future<OpeningWipPageData> loadOpeningWipPage() async {
  final results = await Future.wait<Object>([
    MobileApi.instance.adminProductionMaps(),
    MobileApi.instance.adminApparatus(limit: 10000),
    MobileApi.instance.adminProductionMapQueueSnapshot(),
  ]);
  final orders = results[0] as List<ProductionMapSaved>;
  final apparatus = results[1] as List<AdminApparatus>;
  final snapshot = results[2] as AdminApparatusQueueSnapshot;
  return OpeningWipPageData(
    orders: openingWipEligibleOrders(
      orders: productionOrdersFromMaps(orders),
      stageStatesByOrderId: snapshot.stageStates,
    ),
    apparatus: apparatus,
    queueSnapshot: snapshot,
  );
}
