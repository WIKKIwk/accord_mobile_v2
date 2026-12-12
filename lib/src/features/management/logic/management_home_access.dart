import '../../shared/models/app_models.dart';
import 'sales_manager/home_actions.dart';

class ManagementHomeAccess {
  const ManagementHomeAccess({
    required this.role,
    required this.hasCapability,
    required this.canOpenRoute,
  });

  final UserRole? role;
  final bool Function(String) hasCapability;
  final bool Function(String) canOpenRoute;

  bool get canLoadSummary => hasCapability('party.supplier.read');
  bool get showActionIcons => role != UserRole.salesManager;

  bool showsAction(String routeName) =>
      canOpenRoute(routeName) &&
      (role != UserRole.salesManager ||
          !hiddenSalesHomeActions.contains(routeName));
}
