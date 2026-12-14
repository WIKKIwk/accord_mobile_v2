import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/cards/switch_settings_card.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import 'remote_switch_settings_card.dart';

class AdminLaminationSettingsCard extends StatelessWidget {
  const AdminLaminationSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    String text(String key) =>
        context.l10n.productionText('lamination.settings.$key');
    return RemoteSwitchSettingsCard<AdminLaminationLabelSettings>(
      read: MobileApi.instance.laminationLabelSettings,
      loadError: text('load_failed'),
      saveError: text('save_failed'),
      settings: (value, save) => [
        SwitchSetting(
          key: const ValueKey('lamination-wip-label-switch'),
          title: text('wip_label'),
          subtitle: text('label_description'),
          value: value?.printWipRemainderLabels,
          initialValue: true,
          onChanged: (enabled) => save(() => MobileApi.instance
              .setLaminationLabelSettings(printWipRemainderLabels: enabled)),
        ),
        SwitchSetting(
          key: const ValueKey('lamination-film-label-switch'),
          title: text('film_label'),
          subtitle: text('label_description'),
          value: value?.printFilmRemainderLabels,
          initialValue: true,
          onChanged: (enabled) => save(() => MobileApi.instance
              .setLaminationLabelSettings(printFilmRemainderLabels: enabled)),
        ),
      ],
    );
  }
}
