import '../../../../app/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import 'management_dock.dart';
import '../../../../core/session/session.dart';
import '../../../shared/models/app_models.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../../aparatchi/presentation/widgets/aparatchi_navigation_drawer.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../../core/navigation/drawer_navigation.dart';
import 'management_navigation_drawer.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class ManagementShell extends StatelessWidget {
  const ManagementShell({
    super.key,
    required this.title,
    required this.child,
    required this.activeTab,
    this.selectedRouteName,
    this.subtitle = '',
    this.leading,
    this.actions,
    this.bottomDockFadeStrength,
    this.contentPadding = EdgeInsets.zero,
    this.includeDrawer = true,
    this.operatorShell = false,
    this.primaryFabActions,
    this.showPrimaryFab = true,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final ManagementDockTab? activeTab;
  final String? selectedRouteName;
  final Widget? leading;
  final List<Widget>? actions;
  final ValueListenable<double>? bottomDockFadeStrength;
  final EdgeInsets contentPadding;
  final bool includeDrawer;
  final bool operatorShell;
  final List<FabMenuAction>? primaryFabActions;
  final bool showPrimaryFab;

  void _openDrawerRoute(BuildContext context, String routeName) {
    if (ModalRoute.of(context)?.settings.name == routeName) {
      return;
    }
    DrawerNavigation.openRoute(context, routeName);
  }

  @override
  Widget build(BuildContext context) {
    final director = AppSession.instance.workspaceProfile?.role == UserRole.director;
    return AppShell(
      floatingActionButton: director && primaryFabActions?.isNotEmpty == true
          ? FabOverlayActionMenu(
              actions: primaryFabActions!,
              closedLabel: 'Yuklab olish',
              openLabel: 'Yopish',
              closedIcon: Icons.download_outlined,
            )
          : null,
      backFallbackRoute: includeDrawer && (director || AppSession.instance.inQadoq)
          ? AppRoutes.directorHome : null,
      drawer: !includeDrawer
          ? null
          : operatorShell
          ? AparatchiNavigationDrawer(
              selectedIndex: -1,
              selectedRouteName: selectedRouteName,
              onNavigate: (routeName) => _openDrawerRoute(context, routeName),
            )
          : ManagementNavigationDrawer(
              selectedIndex: 0,
              selectedRouteName: selectedRouteName ?? AppRoutes.adminHome,
              onNavigate: (routeName) => _openDrawerRoute(context, routeName),
            ),
      leading: leading,
      actions: actions,
      title: title,
      subtitle: subtitle,
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      bottom: director ? null : operatorShell
          ? const AparatchiDock(activeTab: null, showPrimaryFab: false)
          : ManagementDock(
        activeTab: activeTab,
        primaryFabActions: primaryFabActions,
        showPrimaryFab: showPrimaryFab,
      ),
      bottomDockFadeStrength: bottomDockFadeStrength,
      contentPadding: contentPadding,
      child: child,
    );
  }
}
