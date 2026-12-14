import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import 'package:material_ui/material_ui.dart';

// The same FAB animation, style and open state used by the other roles.
final ValueNotifier<bool> werkaCreateHubMenuOpen = dockActionMenuOpen;

void showWerkaCreateHubSheet(BuildContext context) {
  final navigator = Navigator.of(context);
  final l10n = context.l10n;
  FabMenuAction action(String title, IconData icon, String route) =>
      FabMenuAction(
          title: title, icon: icon, onTap: () => navigator.pushNamed(route));
  showDockActionMenu(context, actions: [
    action('QR skaner', Icons.qr_code_scanner_rounded,
        AppRoutes.werkaStockEntryQrScan),
    action(l10n.unannouncedTitle, Icons.inventory_2_outlined,
        AppRoutes.werkaUnannouncedSupplier),
    action(l10n.customerIssueTitle, Icons.send_outlined,
        AppRoutes.werkaCustomerIssueCustomer),
    action(l10n.batchDispatchTitle, Icons.playlist_add_check_rounded,
        AppRoutes.werkaBatchDispatch),
    action('Tarozi / printer', Icons.scale_outlined, AppRoutes.gscaleMode),
  ]);
}
