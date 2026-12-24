import '../../../../app/access/route_access.dart';
import '../director_menu.dart';
import 'qadoq_destinations.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/session/session.dart';
import '../../../shared/models/app_models.dart';
import '../../../../core/widgets/navigation/role_navigation_drawer.dart';
import 'package:material_ui/material_ui.dart';

class ManagementNavigationDrawer extends StatelessWidget {
  const ManagementNavigationDrawer({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    this.selectedRouteName,
  });

  final int selectedIndex;
  final ValueChanged<String> onNavigate;
  final String? selectedRouteName;

  @override
  Widget build(BuildContext context) {
    if (AppSession.instance.workspaceProfile?.role == UserRole.director) {
      return DirectorMenu(drawer: true, onNavigate: onNavigate);
    }
    final l10n = context.l10n;
    final destinations = _visibleManagementDrawerDestinations(context);
    final selectedRoute =
        selectedRouteName ?? _routeForLegacyIndex(selectedIndex);
    return RoleNavigationDrawer(
      selectedIndex: selectedIndex,
      selectedRouteName: selectedRoute,
      headerLabel: l10n.adminDrawerSections,
      destinations: destinations,
      onNavigate: onNavigate,
    );
  }
}

String _routeForLegacyIndex(int index) {
  return switch (index) {
    0 => AppSession.instance.homeRoute,
    1 => AppRoutes.adminSuppliers,
    2 => AppRoutes.adminActivity,
    3 => AppRoutes.adminRoles,
    4 => AppRoutes.profile,
    _ => AppRoutes.gscaleMode,
  };
}

List<RoleNavigationDrawerDestination> _visibleManagementDrawerDestinations(
  BuildContext context,
) {
  final l10n = context.l10n;
  final candidates = [
    if (AppSession.instance.inQadoq) ...[
      const RoleNavigationDrawerDestination(
        icon: Icons.arrow_back_rounded,
        selectedIcon: Icons.arrow_back_rounded,
        label: 'Director',
        routeName: AppRoutes.directorHome,
      ),
      for (final (title, icon, route) in qadoqDestinations)
        RoleNavigationDrawerDestination(
          icon: icon, selectedIcon: icon, label: title, routeName: route,
        ),
    ],
    RoleNavigationDrawerDestination(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: l10n.adminHomeNavTitle,
      routeName: AppSession.instance.homeRoute,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.people_outline_rounded,
      selectedIcon: Icons.people_rounded,
      label: l10n.adminUsersTitle,
      routeName: AppRoutes.adminSuppliers,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
      label: l10n.adminProductsTitle,
      routeName: AppSession.instance.workspaceProfile?.role == UserRole.salesManager
          ? AppRoutes.adminItemCreate
          : AppRoutes.adminItemBulkMove,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.account_tree_outlined,
      selectedIcon: Icons.account_tree_rounded,
      label: l10n.adminWorkMapNavTitle,
      routeName: AppRoutes.adminProductionMapOrders,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.assessment_outlined,
      selectedIcon: Icons.assessment_rounded,
      label: l10n.reportTitle,
      routeName: AppRoutes.adminReport,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.qr_code_2_outlined,
      selectedIcon: Icons.qr_code_2_rounded,
      label: l10n.adminText('production.opening_wip.action'),
      routeName: AppRoutes.adminOpeningWip,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
      label: l10n.adminSemiFinishedProductsNavTitle,
      routeName: AppRoutes.adminWipBatches,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications_rounded,
      label: l10n.adminNotificationsNavTitle,
      routeName: AppRoutes.adminNotifications,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.notifications_active_outlined,
      selectedIcon: Icons.notifications_active_rounded,
      label: l10n.adminText('push.title'),
      routeName: AppRoutes.adminPushConfig,
      push: true,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.precision_manufacturing_outlined,
      selectedIcon: Icons.precision_manufacturing_rounded,
      label: l10n.adminEquipmentNavTitle,
      routeName: AppRoutes.adminApparatusSettings,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.school_outlined,
      selectedIcon: Icons.school_rounded,
      label: l10n.adminText('training.title'),
      routeName: AppRoutes.adminTraining,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: l10n.productionText('paddon.management.settings.title'),
      routeName: AppRoutes.adminAdditionalSettings,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.delete_sweep_outlined,
      selectedIcon: Icons.delete_sweep_rounded,
      label: l10n.adminText('emergency_reset.title'),
      routeName: AppRoutes.adminEmergencyReset,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.warehouse_outlined,
      selectedIcon: Icons.warehouse_rounded,
      label: l10n.adminWarehousesNavTitle,
      routeName: AppRoutes.adminWarehouses,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.add_location_alt_outlined,
      selectedIcon: Icons.add_location_alt_rounded,
      label: l10n.adminFactoryStatesNavTitle,
      routeName: AppRoutes.adminFactoryLocations,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.rule_outlined,
      selectedIcon: Icons.rule_rounded,
      label: l10n.adminRawMaterialRulesNavTitle,
      routeName: AppRoutes.adminRawMaterialSettings,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.straighten_outlined,
      selectedIcon: Icons.straighten_rounded,
      label: l10n.adminText('home.raw_material_microns'),
      routeName: AppRoutes.adminCalculateMaterials,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
      label: l10n.adminWorkersNavTitle,
      routeName: AppRoutes.adminWorkerSettings,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.admin_panel_settings_outlined,
      selectedIcon: Icons.admin_panel_settings_rounded,
      label: l10n.adminRolesTitle,
      routeName: AppRoutes.adminRoles,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.telegram_outlined,
      selectedIcon: Icons.telegram,
      label: l10n.adminTelegramTitle,
      routeName: AppRoutes.adminTelegram,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.account_tree_outlined,
      selectedIcon: Icons.account_tree_rounded,
      label: l10n.adminProductGroupsNavTitle,
      routeName: AppRoutes.adminItemGroupCreate,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.monitor_heart_outlined,
      selectedIcon: Icons.monitor_heart_rounded,
      label: l10n.adminServerStatusNavTitle,
      routeName: AppRoutes.adminServerMonitor,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: l10n.profileTitle,
      routeName: AppRoutes.profile,
      push: true,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.swap_horiz_rounded,
      selectedIcon: Icons.swap_horiz_rounded,
      label: l10n.adminScalesModeNavTitle,
      routeName: AppRoutes.gscaleMode,
      push: true,
    ),
    RoleNavigationDrawerDestination(
      icon: Icons.content_cut_rounded,
      selectedIcon: Icons.content_cut_rounded,
      label: l10n.adminCuttingNavTitle,
      routeName: AppRoutes.rezkaSplit,
      push: true,
    ),
  ];
  return candidates
      .where((destination) => RouteAccess.canOpen(destination.routeName))
      .toList(growable: false);
}
