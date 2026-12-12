import '../../../../app/app_routes.dart';

/// These destinations stay out of the sales menu even with wider grants.
const hiddenSalesHomeActions = <String>{
  AppRoutes.adminItemCreate,
  AppRoutes.adminUserCreate,
  AppRoutes.adminSuppliers,
  AppRoutes.adminProductionMapTest,
};
