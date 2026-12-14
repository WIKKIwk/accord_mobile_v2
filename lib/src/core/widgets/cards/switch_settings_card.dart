import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../feedback/inline_retry_message.dart';

class SwitchSetting {
  const SwitchSetting({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.initialValue = false,
  });

  final Key key;
  final String title;
  final String subtitle;
  final bool? value;
  final bool initialValue;
  final ValueChanged<bool> onChanged;
}

class SwitchSettingsCard extends StatelessWidget {
  const SwitchSettingsCard({
    super.key,
    required this.settings,
    required this.busy,
    required this.error,
    required this.onRetry,
  });

  final List<SwitchSetting> settings;
  final bool busy;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final setting in settings)
            SwitchListTile(
              key: setting.key,
              title: Text(setting.title),
              subtitle: Text(setting.subtitle),
              value: setting.value ?? setting.initialValue,
              onChanged: busy || error != null || setting.value == null
                  ? null
                  : setting.onChanged,
            ),
          if (busy) const LinearProgressIndicator(),
          if (error case final message?)
            InlineRetryMessage(
              message: message,
              onRetry: onRetry,
              retryLabel: context.l10n.retry,
              retryIcon: Icons.refresh,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            ),
        ],
      ),
    );
  }
}
