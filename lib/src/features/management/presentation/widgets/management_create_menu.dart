import 'package:material_ui/material_ui.dart';

import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';

void showManagementCreateMenu(BuildContext context) {
  showDockRouteMenu(context, destinations: _creationDestinations);
}

List<DockMenuDestination> _creationDestinations(BuildContext context) {
  final l10n = context.l10n;
  final candidates = [
    DockMenuDestination(
      key: const ValueKey('admin-hub-user-create'),
      title: l10n.adminCreateUserTitle,
      icon: Icons.group_add_outlined,
      routeName: AppRoutes.adminUserCreate,
    ),
    DockMenuDestination(
      key: const ValueKey('admin-hub-item-create'),
      title: l10n.adminCreateItemTitle,
      icon: Icons.inventory_2_outlined,
      routeName: AppRoutes.adminItemCreate,
    ),
    DockMenuDestination(
      key: const ValueKey('admin-hub-progress-qr-scan'),
      title: l10n.adminQrScanTitle,
      icon: Icons.qr_code_scanner_rounded,
      routeName: AppRoutes.adminProgressQrScan,
    ),
    DockMenuDestination(
      key: const ValueKey('admin-hub-quick-orders'),
      title: l10n.adminQuickOrdersTitle,
      icon: Icons.list_alt_outlined,
      routeName: AppRoutes.adminCalculateOrders,
    ),
    DockMenuDestination(
      key: const ValueKey('admin-hub-calculate-order-create'),
      title: l10n.adminOpenOrderTitle,
      icon: Icons.add_task_outlined,
      routeName: AppRoutes.adminCalculate,
    ),
  ];
  return candidates
      .where((action) => RouteAccess.canOpen(action.routeName))
      .toList(growable: false);
}
