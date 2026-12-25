import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/navigation/app_root_navigation.dart';
import '../../../../core/navigation/profile_route_overlay_notifier.dart';
import '../../../../core/native_dock_bridge.dart';
import '../../../../core/widgets/navigation/role_dock.dart';
import '../../../../core/session/session.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import 'director_dock.dart';
import 'management_create_menu.dart';
import '../../../shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';

enum ManagementDockTab { home, user, suppliers, settings, activity }

class ManagementDock extends StatelessWidget {
  const ManagementDock({
    super.key,
    required this.activeTab,
    this.compact = true,
    this.tightToEdges = true,
    this.showPrimaryFab = true,
    this.primaryFabActions,
    this.primaryAction,
  });

  final ManagementDockTab? activeTab;
  final bool compact;
  final bool tightToEdges;
  final bool showPrimaryFab;
  final List<FabMenuAction>? primaryFabActions;
  final Widget? primaryAction;

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final homeLabel = l10n?.adminHomeNavTitle ?? 'Uy';
    final userLabel = l10n?.adminUserTitle ?? 'Foydalanuvchi';
    final createLabel = l10n?.adminCreateTitle ?? 'Yangi';
    final activityLabel = l10n?.adminActivityNavTitle ?? 'Faoliyat';
    if (AppSession.instance.profile?.role == UserRole.director) {
      final hasExplicitActions = primaryFabActions?.isNotEmpty ?? false;
      final canUseQadoqCreate = AppSession.instance.inQadoq &&
          !hasExplicitActions &&
          primaryAction == null &&
          RouteAccess.canOpen(AppRoutes.adminCreateHub);
      return DirectorDock(
        compact: compact,
        tightToEdges: tightToEdges,
        showPrimaryFab: showPrimaryFab &&
            (primaryAction != null || hasExplicitActions || canUseQadoqCreate),
        primaryFabActions: primaryFabActions,
        primaryAction: primaryAction,
        primaryLabel: createLabel,
        onPrimaryFabTap:
            canUseQadoqCreate ? () => showManagementCreateMenu(context) : null,
      );
    }
    return AnimatedBuilder(
      animation: Listenable.merge([
        NativeDockBridge.instance,
        ProfileRouteOverlayNotifier.instance,
      ]),
      builder: (context, _) {
        final destinations = _visibleDestinations(
          homeLabel: homeLabel,
          userLabel: userLabel,
          createLabel: createLabel,
          activityLabel: activityLabel,
          includePrimaryAction: primaryAction != null,
        );
        final effectiveShowPrimaryFab = showPrimaryFab &&
            !ProfileRouteOverlayNotifier.instance.obscuresDockPrimaryFab &&
            destinations.any((destination) => destination.primary);
        final selectedIndex = activeTab == null
            ? -1
            : destinations.indexWhere(
                (destination) => destination.tab == activeTab,
              );
        final bool selectionVisible = selectedIndex >= 0;
        final effectiveSelectedIndex = selectedIndex >= 0 ? selectedIndex : 0;

        return ValueListenableBuilder<bool>(
          valueListenable: dockActionMenuOpen,
          builder: (context, menuOpen, _) {
            void handleSelection(int index) {
              if (index < 0 || index >= destinations.length) {
                return;
              }
              final destination = destinations[index];
              if (destination.primary) {
                final actions = primaryFabActions;
                if (actions == null) {
                  showManagementCreateMenu(context);
                } else {
                  showDockActionMenu(context, actions: actions);
                }
                return;
              }
              final currentRoute = ModalRoute.of(context)?.settings.name;
              if (activeTab == destination.tab &&
                  !(destination.tab == ManagementDockTab.home &&
                      currentRoute != AppSession.instance.homeRoute)) {
                return;
              }
              AppRootNavigation.replaceRootRoute(
                context,
                destination.routeName,
              );
            }

            return RoleDock(
              compact: compact,
              tightToEdges: tightToEdges,
              selectionVisible: selectionVisible,
              selectedIndex: effectiveSelectedIndex,
              primaryVisible: !menuOpen && effectiveShowPrimaryFab,
              primaryAction: primaryAction,
              destinations: [
                for (var i = 0; i < destinations.length; i++)
                  RoleDockDestination(
                    id: destinations[i].id,
                    label: destinations[i].label,
                    icon: destinations[i].icon,
                    selectedIcon: destinations[i].selectedIcon,
                    active: activeTab == destinations[i].tab,
                    primary: destinations[i].primary,
                    routeName: destinations[i].primary
                        ? null
                        : destinations[i].routeName,
                    replaceStack: !destinations[i].primary,
                    onTap: () => handleSelection(i),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ManagementDockDestination {
  const _ManagementDockDestination({
    required this.id,
    required this.tab,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.routeName,
    this.primary = false,
  });

  final String id;
  final ManagementDockTab? tab;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String routeName;
  final bool primary;
}

List<_ManagementDockDestination> _visibleDestinations({
  required String homeLabel,
  required String userLabel,
  required String createLabel,
  required String activityLabel,
  required bool includePrimaryAction,
}) {
  final candidates = [
    _ManagementDockDestination(
      id: 'admin-home',
      tab: ManagementDockTab.home,
      label: homeLabel,
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      routeName: AppSession.instance.homeRoute,
    ),
    _ManagementDockDestination(
      id: 'admin-user',
      tab: ManagementDockTab.user,
      label: userLabel,
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      routeName: AppRoutes.adminSuppliers,
    ),
    _ManagementDockDestination(
      id: 'admin-create',
      // The plus button is an action, not a selected navigation tab.
      tab: null,
      label: createLabel,
      icon: Icons.add_rounded,
      selectedIcon: Icons.add_rounded,
      routeName: AppRoutes.adminCreateHub,
      primary: true,
    ),
    _ManagementDockDestination(
      id: 'admin-activity',
      tab: ManagementDockTab.activity,
      label: activityLabel,
      icon: Icons.history_outlined,
      selectedIcon: Icons.history_rounded,
      routeName: AppRoutes.adminActivity,
    ),
  ];
  return candidates
      .where((destination) =>
          (destination.primary && includePrimaryAction) ||
          RouteAccess.canOpen(destination.routeName))
      .toList(growable: false);
}
