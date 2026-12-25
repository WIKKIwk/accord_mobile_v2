import 'package:material_ui/material_ui.dart';

import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/native_dock_bridge.dart';
import '../../../../core/navigation/profile_route_overlay_notifier.dart';
import '../../../../core/session/session.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../../core/widgets/navigation/role_dock.dart';
import '../../../shared/models/app_models.dart';

enum DirectorDockTab { home, stats, staff, profile }

final ValueNotifier<int> directorHomeResetRevision = ValueNotifier<int>(0);

class DirectorDock extends StatelessWidget {
  const DirectorDock({
    super.key,
    this.activeTab,
    this.onHomeTap,
    this.compact = true,
    this.tightToEdges = true,
    this.showPrimaryFab = false,
    this.primaryFabActions,
    this.primaryAction,
    this.onPrimaryFabTap,
    this.primaryLabel = 'Amallar',
    this.primaryIcon = Icons.add_rounded,
  });

  final DirectorDockTab? activeTab;
  final VoidCallback? onHomeTap;
  final bool compact;
  final bool tightToEdges;
  final bool showPrimaryFab;
  final List<FabMenuAction>? primaryFabActions;
  final Widget? primaryAction;
  final VoidCallback? onPrimaryFabTap;
  final String primaryLabel;
  final IconData primaryIcon;

  @override
  Widget build(BuildContext context) {
    if (AppSession.instance.profile?.role != UserRole.director) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: Listenable.merge([
        NativeDockBridge.instance,
        ProfileRouteOverlayNotifier.instance,
      ]),
      builder: (context, _) {
        final hasPrimary = showPrimaryFab &&
            !ProfileRouteOverlayNotifier.instance.obscuresDockPrimaryFab &&
            (primaryAction != null ||
                onPrimaryFabTap != null ||
                (primaryFabActions?.isNotEmpty ?? false));
        final destinations = _visibleDestinations(
          includePrimary: hasPrimary,
          primaryLabel: primaryLabel,
          primaryIcon: primaryIcon,
        );
        final selectedIndex = activeTab == null
            ? -1
            : destinations.indexWhere((d) => d.tab == activeTab);
        final selectionVisible = selectedIndex >= 0;
        final effectiveSelectedIndex = selectedIndex >= 0 ? selectedIndex : 0;

        return ValueListenableBuilder<bool>(
          valueListenable: dockActionMenuOpen,
          builder: (context, menuOpen, _) {
            void handleSelection(int index) {
              if (index < 0 || index >= destinations.length) return;
              final destination = destinations[index];
              if (destination.primary) {
                final actions = primaryFabActions;
                if (actions != null && actions.isNotEmpty) {
                  showDockActionMenu(context, actions: actions);
                } else {
                  onPrimaryFabTap?.call();
                }
                return;
              }
              _navigateDirectorTab(
                context,
                destination.tab!,
                destination.routeName,
                onHomeTap: onHomeTap,
              );
            }

            return RoleDock(
              compact: compact,
              tightToEdges: tightToEdges,
              showChat: false,
              selectionVisible: selectionVisible,
              selectedIndex: effectiveSelectedIndex,
              primaryVisible: !menuOpen && hasPrimary,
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

int _pendingDirectorNavigationToken = 0;

void _navigateDirectorTab(
  BuildContext context,
  DirectorDockTab tab,
  String routeName, {
  VoidCallback? onHomeTap,
}) {
  final session = AppSession.instance;
  if (session.profile?.role != UserRole.director ||
      !RouteAccess.canOpen(routeName)) {
    return;
  }
  final currentRoute = ModalRoute.of(context)?.settings.name;
  final inWorkspace = session.inQadoq || session.preparationWorkspace != null;
  if (tab == DirectorDockTab.home) {
    if (!inWorkspace && currentRoute == AppRoutes.directorHome) {
      onHomeTap?.call();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _pendingDirectorNavigationToken++;
    directorHomeResetRevision.value++;
    Navigator.of(context).popUntil(
      (route) => route.isFirst || route.settings.name == AppRoutes.directorHome,
    );
    return;
  }
  if (!inWorkspace && currentRoute == routeName) {
    return;
  }
  FocusManager.instance.primaryFocus?.unfocus();
  final navigator = Navigator.of(context);
  final shouldPopToHome = inWorkspace ||
      (currentRoute != null && currentRoute != AppRoutes.directorHome);
  if (shouldPopToHome) {
    navigator.popUntil(
      (route) => route.isFirst || route.settings.name == AppRoutes.directorHome,
    );
  }
  final token = ++_pendingDirectorNavigationToken;
  if (inWorkspace) {
    // Allow popped workspace routes (`DirectorQadoqScreen` / `_DirectorSectionHome`)
    // to finish `leaveQadoq` / `leavePreparation` before the new screen captures
    // `currentSessionReadScope()`.
    Future<void>.microtask(() {
      if (token != _pendingDirectorNavigationToken || !navigator.mounted) {
        return;
      }
      if (AppSession.instance.profile?.role != UserRole.director ||
          !RouteAccess.canOpen(routeName)) {
        return;
      }
      navigator.pushNamed(routeName);
    });
  } else {
    navigator.pushNamed(routeName);
  }
}

class _DirectorDockDestination {
  const _DirectorDockDestination({
    required this.id,
    required this.tab,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.routeName,
    this.primary = false,
  });

  final String id;
  final DirectorDockTab? tab;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String routeName;
  final bool primary;
}

List<_DirectorDockDestination> _visibleDestinations({
  required bool includePrimary,
  required String primaryLabel,
  required IconData primaryIcon,
}) {
  final candidates = [
    const _DirectorDockDestination(
      id: 'director-home',
      tab: DirectorDockTab.home,
      label: 'Uy',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      routeName: AppRoutes.directorHome,
    ),
    const _DirectorDockDestination(
      id: 'director-stats',
      tab: DirectorDockTab.stats,
      label: 'Statistika',
      icon: Icons.assessment_outlined,
      selectedIcon: Icons.assessment_rounded,
      routeName: AppRoutes.directorStats,
    ),
    if (includePrimary)
      _DirectorDockDestination(
        id: 'director-primary',
        tab: null,
        label: primaryLabel,
        icon: primaryIcon,
        selectedIcon: primaryIcon,
        routeName: '',
        primary: true,
      ),
    const _DirectorDockDestination(
      id: 'director-staff',
      tab: DirectorDockTab.staff,
      label: 'Xodimlar',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
      routeName: AppRoutes.directorStaff,
    ),
    const _DirectorDockDestination(
      id: 'director-profile',
      tab: DirectorDockTab.profile,
      label: 'Profil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      routeName: AppRoutes.profile,
    ),
  ];
  return candidates
      .where((d) => d.primary || RouteAccess.canOpen(d.routeName))
      .toList(growable: false);
}
