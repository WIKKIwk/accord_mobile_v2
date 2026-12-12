import 'package:flutter/material.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/navigation/drawer_navigation.dart';
import '../../../../core/session/session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../material_taminotchi/presentation/widgets/material_taminotchi_dock.dart';
import '../../../material_taminotchi/presentation/widgets/material_taminotchi_navigation_drawer.dart';
import '../../logic/material_taminotchi/assignment_scope.dart';
import 'raw_material_assignment_panel.dart';

class RawMaterialAssignmentScreen extends StatelessWidget {
  const RawMaterialAssignmentScreen({
    super.key,
    this.initialBarcode = '',
  }) : _supplyOnly = false;

  const RawMaterialAssignmentScreen.supplyOnly({
    super.key,
    this.initialBarcode = '',
  }) : _supplyOnly = true;

  final bool _supplyOnly;
  final String initialBarcode;

  @override
  Widget build(BuildContext context) {
    final scope = RawMaterialAssignmentScope(
      AppSession.instance.profile,
      supplyOnly: _supplyOnly,
    );
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 128;
    return AppShell(
      drawer: scope.useSupplyLayout
          ? MaterialTaminotchiNavigationDrawer(
              selectedRouteName: AppRoutes.adminRawMaterialAssignments,
              onNavigate: (routeName) {
                final current = ModalRoute.of(context)?.settings.name;
                if (current == routeName) {
                  return;
                }
                Navigator.of(context).pushReplacementNamed(routeName);
              },
            )
          : ManagementNavigationDrawer(
              selectedIndex: 0,
              selectedRouteName: AppRoutes.adminRawMaterialSettings,
              onNavigate: (routeName) =>
                  DrawerNavigation.openRoute(context, routeName),
            ),
      title: scope.useSupplyLayout
          ? context.l10n.adminText('raw_material.assign_title')
          : context.l10n.adminText('raw_material.settings_title'),
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: scope.useSupplyLayout
          ? AppTheme.nativeAppBarTitleStyle(context)
          : null,
      preferNativeTitle: scope.useSupplyLayout,
      bottom: scope.useSupplyLayout
          ? const MaterialTaminotchiDock()
          : const ManagementDock(activeTab: ManagementDockTab.settings),
      contentPadding: EdgeInsets.zero,
      child: RawMaterialAssignmentPanel(
        bottomPadding: bottomPadding,
        groupScopeReady: scope.groupScopeReady,
        initialBarcode: initialBarcode,
      ),
    );
  }
}
