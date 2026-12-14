import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/navigation/role_navigation_drawer.dart';
import 'package:material_ui/material_ui.dart';

class WerkaNavigationDrawer extends StatelessWidget {
  const WerkaNavigationDrawer({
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
    final l10n = context.l10n;
    return RoleNavigationDrawer(
      selectedIndex: selectedIndex,
      selectedRouteName: selectedRouteName,
      onNavigate: onNavigate,
      destinations: [
        RoleNavigationDrawerDestination(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home_rounded,
          label: l10n.homeNavTitle,
          routeName: AppRoutes.werkaHome,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.notifications_outlined,
          selectedIcon: Icons.notifications_rounded,
          label: l10n.notificationsShortTitle,
          routeName: AppRoutes.werkaNotifications,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.archive_outlined,
          selectedIcon: Icons.archive_rounded,
          label: l10n.archiveNavTitle,
          routeName: AppRoutes.werkaArchive,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          label: l10n.profileTitle,
          routeName: AppRoutes.profile,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.swap_horiz_rounded,
          selectedIcon: Icons.swap_horiz_rounded,
          label: l10n.adminScalesModeNavTitle,
          routeName: AppRoutes.gscaleMode,
          push: true,
        ),
        if (RouteAccess.canOpen(AppRoutes.inventoryMovements))
          const RoleNavigationDrawerDestination(
            icon: Icons.inventory_outlined,
            selectedIcon: Icons.inventory_rounded,
            label: 'Joylashtirish va transfer',
            routeName: AppRoutes.inventoryMovements,
            push: true,
          ),
        if (RouteAccess.canOpen(AppRoutes.adminWarehouses))
          RoleNavigationDrawerDestination(
            icon: Icons.warehouse_outlined,
            selectedIcon: Icons.warehouse_rounded,
            label: l10n.adminText('warehouse.my_warehouse'),
            routeName: AppRoutes.adminWarehouses,
            push: true,
          ),
      ],
    );
  }
}
