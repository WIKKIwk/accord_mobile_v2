import 'connection_settings_form.dart';
import '../../../../core/localization/app_localizations.dart';
import '../models/telegram_models.dart';
import 'package:material_ui/material_ui.dart';

class TelegramBotSettingsInput {
  const TelegramBotSettingsInput({
    required this.botUsername,
    required this.botToken,
  });

  final String botUsername;
  final String botToken;
}

class TelegramBotSettingsSheet extends StatefulWidget {
  const TelegramBotSettingsSheet({
    super.key,
    required this.initial,
  });

  final TelegramBotSettings initial;

  @override
  State<TelegramBotSettingsSheet> createState() =>
      _TelegramBotSettingsSheetState();
}

class _TelegramBotSettingsSheetState extends State<TelegramBotSettingsSheet> {
  late final TextEditingController _usernameController;
  late final TextEditingController _tokenController;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: widget.initial.botUsername,
    );
    _tokenController = TextEditingController();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _submit() {
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      return;
    }
    Navigator.of(context).pop(
      TelegramBotSettingsInput(
        botUsername: username,
        botToken: _tokenController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ConnectionSettingsForm(
      title: l10n.adminTelegramBotSettingsTitle,
      subtitle: l10n.adminTelegramBotSettingsSubtitle,
      identifierController: _usernameController,
      identifierDecoration: InputDecoration(
        labelText: l10n.adminTelegramBotUsernameLabel,
        hintText: 'accord_order_bot',
        prefixText: '@',
      ),
      secretController: _tokenController,
      secretDecoration: InputDecoration(
        labelText: l10n.adminTelegramBotTokenLabel,
        hintText:
            widget.initial.tokenConfigured ? widget.initial.tokenHint : null,
      ),
      helpText: l10n.adminTelegramBotTokenHint,
      saveLabel: l10n.adminTelegramSaveBotSettings,
      onSubmit: _submit,
    );
  }
}
