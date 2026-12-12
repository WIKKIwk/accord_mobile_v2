import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../directory/presentation/users/user_directory_screen.dart';
import '../../management/presentation/widgets/management_dock.dart';
import 'widgets/admin_party_create_scaffold.dart';
import 'package:flutter/material.dart';

class AdminSupplierCreateScreen extends StatelessWidget {
  const AdminSupplierCreateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminPartyCreateScaffold(
      title: context.l10n.adminText('user.add_supplier'),
      nameLabel: context.l10n.adminText('user.name'),
      phoneLabel: context.l10n.adminText('user.phone'),
      submitLabel: context.l10n.adminText('user.add_supplier'),
      savingLabel: context.l10n.adminText('user.saving'),
      activeTab: ManagementDockTab.user,
      onCreate: (name, phone) {
        return MobileApi.instance.adminCreateSupplier(
          name: name,
          phone: phone,
        );
      },
      onCreated: () {
        UserDirectoryScreen.invalidateCache();
      },
    );
  }
}
