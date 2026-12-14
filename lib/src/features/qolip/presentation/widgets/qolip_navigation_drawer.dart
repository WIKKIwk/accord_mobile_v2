import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../../core/session/session.dart';
import '../../../shared/models/app_models.dart';
import '../qolip_home_navigation.dart';
import 'package:material_ui/material_ui.dart';

class QolipNavigationDrawer extends StatelessWidget {
  const QolipNavigationDrawer({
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
      onNavigate: (route) {
        if (route == AppRoutes.qolipHome &&
            AppSession.instance.profile?.role == UserRole.qolipchi) {
          QolipHomeNavigation.open(context);
        } else {
          onNavigate(route);
        }
      },
      destinations: [
        RoleNavigationDrawerDestination(
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view_rounded,
          label: l10n.homeNavTitle,
          routeName: AppRoutes.qolipHome,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.view_module_outlined,
          selectedIcon: Icons.view_module_rounded,
          label: l10n.qolipText('nav.blocks'),
          routeName: AppRoutes.qolipBlocks,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          label: l10n.qolipText('nav.molds'),
          routeName: AppRoutes.qolipProducts,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.assignment_return_outlined,
          selectedIcon: Icons.assignment_return_rounded,
          label: l10n.qolipText('nav.ledger'),
          routeName: AppRoutes.qolipCheckouts,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.swap_horiz_outlined,
          selectedIcon: Icons.swap_horiz_rounded,
          label: l10n.qolipText('nav.transfer'),
          routeName: AppRoutes.qolipLocationTransfer,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.format_list_numbered_outlined,
          selectedIcon: Icons.format_list_numbered_rounded,
          label: l10n.qolipText('nav.sequence'),
          routeName: AppRoutes.supplySequence,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.task_alt_outlined,
          selectedIcon: Icons.task_alt_rounded,
          label: l10n.qolipText('nav.tasks'),
          routeName: AppRoutes.qolipTasks,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          label: l10n.profileTitle,
          routeName: AppRoutes.profile,
        ),
        if (AppSession.instance.profile?.role == UserRole.qolipchi)
          RoleNavigationDrawerDestination(
            icon: Icons.drive_file_move_outlined,
            selectedIcon: Icons.drive_file_move_rounded,
            label: l10n.qolipText('product_transfer.title'),
            routeName: AppRoutes.qolipProductTransfer,
          ),
        RoleNavigationDrawerDestination(
          icon: Icons.layers_outlined,
          selectedIcon: Icons.layers_rounded,
          label: l10n.qolipManagementText('title'),
          routeName: AppRoutes.qolipSets,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.build_outlined,
          selectedIcon: Icons.build_rounded,
          label: l10n.qolipReworkText('title'),
          routeName: AppRoutes.qolipReworks,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          label: l10n.qolipStorageText('paddons'),
          routeName: AppRoutes.qolipPaddons,
        ),
        RoleNavigationDrawerDestination(
          icon: Icons.archive_outlined,
          selectedIcon: Icons.archive_rounded,
          label: l10n.qolipStorageText('archive'),
          routeName: AppRoutes.qolipArchive,
        ),
      ],
    );
  }
}
