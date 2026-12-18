import 'package:material_ui/material_ui.dart';
import '../../../app/access/route_access.dart';
import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/navigation/app_root_navigation.dart';
import '../../../core/session/session.dart';
import '../../../core/widgets/navigation/role_dock.dart';
import '../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../shared/models/app_models.dart';

String get rawMaterialSplitHomeRoute =>
    AppSession.instance.profile?.role == UserRole.tayyorlovIshchisi
        ? AppRoutes.preparationWorkerQueue
        : AppRoutes.rawMaterialSplit;

class RawMaterialSplitDock extends StatelessWidget {
  const RawMaterialSplitDock(
      {super.key, this.profile = false, this.daily = false});
  final bool daily;
  final bool profile;
  @override
  Widget build(BuildContext context) => RoleDock(
          compact: true,
          tightToEdges: true,
          selectionVisible: !daily,
          selectedIndex: profile ? 1 : 0,
          destinations: [
            RoleDockDestination(
                id: 'rawMaterialSplit-home',
                label: 'Rezka',
                icon: Icons.content_cut,
                selectedIcon: Icons.content_cut,
                active: !profile,
                routeName: rawMaterialSplitHomeRoute,
                onTap: () => AppRootNavigation.replaceRootRoute(
                    context, rawMaterialSplitHomeRoute)),
            RoleDockDestination(
                id: 'rawMaterialSplit-profile',
                label: 'Profil',
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
                active: profile,
                routeName: AppRoutes.profile,
                onTap: () => AppRootNavigation.replaceRootRoute(
                    context, AppRoutes.profile)),
          ]);
}

class RawMaterialSplitDrawer extends StatelessWidget {
  final bool metalayzer;
  const RawMaterialSplitDrawer({
    this.metalayzer = false,
    super.key,
    this.profile = false,
    this.history = false,
    this.daily = false,
  });
  final bool profile;
  final bool history;
  final bool daily;
  @override
  Widget build(BuildContext context) => RoleNavigationDrawer(
          selectedIndex: 0,
          selectedRouteName: profile
              ? AppRoutes.profile
              : history
                  ? AppRoutes.rawMaterialSplitHistory
                  : daily
                      ? AppRoutes.preparationWorkerDaily
                      : rawMaterialSplitHomeRoute,
          headerLabel: metalayzer ? 'Metalayzer' : 'Rezka',
          onNavigate: (route) =>
              AppRootNavigation.replaceRootRoute(context, route),
          destinations: [
            RoleNavigationDrawerDestination(
                label: metalayzer ? 'Metalayzer' : 'Rezka',
                icon: metalayzer ? Icons.format_list_numbered_rounded : Icons.content_cut,
                selectedIcon: metalayzer ? Icons.format_list_numbered_rounded : Icons.content_cut,
                routeName: rawMaterialSplitHomeRoute),
            if (!metalayzer) const RoleNavigationDrawerDestination(
                label: 'Rezka tarixi',
                icon: Icons.history_outlined,
                selectedIcon: Icons.history_rounded,
                routeName: AppRoutes.rawMaterialSplitHistory),
            if (!metalayzer && RouteAccess.canOpen(AppRoutes.preparationWorkerDaily))
              RoleNavigationDrawerDestination(
                  label: context.l10n.productionText('worker.daily'),
                  icon: Icons.today_outlined,
                  selectedIcon: Icons.today,
                  routeName: AppRoutes.preparationWorkerDaily),
            const RoleNavigationDrawerDestination(
                label: 'Profil',
                icon: Icons.person_outline,
                selectedIcon: Icons.person,
                routeName: AppRoutes.profile),
          ]);
}
