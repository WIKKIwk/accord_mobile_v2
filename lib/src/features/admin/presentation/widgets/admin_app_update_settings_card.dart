import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/cards/switch_settings_card.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import 'remote_switch_settings_card.dart';

class AdminAppUpdateSettingsCard extends StatelessWidget {
  const AdminAppUpdateSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return RemoteSwitchSettingsCard<bool>(
      read: MobileApi.instance.mandatoryAppUpdatesEnabled,
      loadError: l10n.appUpdateSettingsLoadFailed,
      saveError: l10n.appUpdateSettingsSaveFailed,
      settings: (value, save) => [
        SwitchSetting(
          key: const ValueKey('mandatory-app-update-switch'),
          title: l10n.appUpdateMandatorySettingTitle,
          subtitle: l10n.appUpdateMandatorySettingBody,
          value: value,
          onChanged: (enabled) => save(
              () => MobileApi.instance.setMandatoryAppUpdatesEnabled(enabled)),
        ),
      ],
    );
  }
}
