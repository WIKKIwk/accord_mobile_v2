import 'package:flutter/widgets.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../data/user_creation_repository.dart';
import '../../state/user_directory_cache.dart';
import '../widgets/party_create_scaffold.dart';

class PartyCreateScreen extends StatelessWidget {
  const PartyCreateScreen.customer({super.key})
      : _label = 'user.add_customer',
        _activeTab = ManagementDockTab.settings,
        _create = createDirectoryCustomer;

  const PartyCreateScreen.supplier({super.key})
      : _label = 'user.add_supplier',
        _activeTab = ManagementDockTab.user,
        _create = createDirectorySupplier;

  final String _label;
  final ManagementDockTab _activeTab;
  final Future<void> Function({required String name, required String phone})
      _create;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = l10n.adminText(_label);
    return PartyCreateScaffold(
      title: title,
      nameLabel: l10n.adminText('user.name'),
      phoneLabel: l10n.adminText('user.phone'),
      submitLabel: title,
      savingLabel: l10n.adminText('user.saving'),
      activeTab: _activeTab,
      onCreate: (name, phone) => _create(name: name, phone: phone),
      onCreated: UserDirectoryCache.instance.invalidate,
    );
  }
}
