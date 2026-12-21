import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import 'widgets/management_shell.dart';

class ProductionReportScreen extends StatelessWidget {
  const ProductionReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ManagementShell(
      title: l10n.reportTitle,
      selectedRouteName: AppRoutes.adminReport,
      activeTab: null,
      showPrimaryFab: false,
      child: DefaultTabController(
        length: 1,
        child: Builder(
          builder: (context) => Column(
            children: [
              SurfaceTabBar(
                controller: DefaultTabController.of(context),
                tabs: [Tab(text: l10n.adminText('production.orders'))],
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.reportEmpty,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
