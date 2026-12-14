import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/cards/switch_settings_card.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import 'remote_switch_settings_card.dart';

class AdminQolipStartSettingsCard extends StatelessWidget {
  const AdminQolipStartSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    String text(String key) =>
        context.l10n.productionText('qolip.start.settings.$key');
    return RemoteSwitchSettingsCard<AdminQolipStartSettings>(
      read: MobileApi.instance.qolipStartSettings,
      loadError: text('load_failed'),
      saveError: text('save_failed'),
      settings: (value, save) => [
        SwitchSetting(
          key: const ValueKey('qolip-automatic-confirmation-switch'),
          title: text('title'),
          subtitle: text('description'),
          value: value?.automaticConfirmationEnabled,
          onChanged: (enabled) => save(() =>
              MobileApi.instance.setQolipAutomaticConfirmationEnabled(enabled)),
        ),
      ],
    );
  }
}
