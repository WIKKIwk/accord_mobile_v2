import 'package:material_ui/material_ui.dart';

import 'connection_settings_form.dart';
import '../../../../core/localization/app_localizations.dart';
import '../models/telegram_models.dart';

class TelegramUserbotSettingsInput {
  const TelegramUserbotSettingsInput({
    required this.apiId,
    required this.apiHash,
  });

  final int apiId;
  final String apiHash;
}

class TelegramUserbotSettingsSheet extends StatefulWidget {
  const TelegramUserbotSettingsSheet({
    super.key,
    required this.initial,
  });

  final TelegramUserbotSettings initial;

  @override
  State<TelegramUserbotSettingsSheet> createState() =>
      _TelegramUserbotSettingsSheetState();
}

class _TelegramUserbotSettingsSheetState
    extends State<TelegramUserbotSettingsSheet> {
  late final TextEditingController _apiIdController;
  late final TextEditingController _apiHashController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _apiIdController = TextEditingController(
      text: widget.initial.apiId?.toString() ?? '',
    );
    _apiHashController = TextEditingController();
  }

  @override
  void dispose() {
    _apiIdController.dispose();
    _apiHashController.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final apiId = int.tryParse(_apiIdController.text.trim());
    final apiHash = _apiHashController.text.trim();
    if (apiId == null || apiId <= 0) {
      setState(() => _error = l10n.adminTelegramUserbotApiIdInvalid);
      return;
    }
    if (apiHash.isEmpty && !widget.initial.apiHashConfigured) {
      setState(() => _error = l10n.adminTelegramUserbotApiHashRequired);
      return;
    }
    if (apiHash.isNotEmpty &&
        (apiHash.length != 32 ||
            !RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(apiHash))) {
      setState(() => _error = l10n.adminTelegramUserbotApiHashInvalid);
      return;
    }
    Navigator.of(context).pop(
      TelegramUserbotSettingsInput(apiId: apiId, apiHash: apiHash),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ConnectionSettingsForm(
      title: l10n.adminTelegramUserbotSettingsTitle,
      subtitle: l10n.adminTelegramUserbotSettingsSubtitle,
      identifierController: _apiIdController,
      identifierKeyboard: TextInputType.number,
      identifierDecoration: InputDecoration(
        labelText: l10n.adminTelegramUserbotApiIdLabel,
      ),
      secretController: _apiHashController,
      secretSuggestions: false,
      secretDecoration: InputDecoration(
        labelText: l10n.adminTelegramUserbotApiHashLabel,
        hintText: widget.initial.apiHashConfigured
            ? l10n.adminTelegramUserbotApiHashKeepHint
            : '32 ta hex belgi',
      ),
      errorText: _error,
      saveLabel: l10n.adminTelegramSaveUserbotSettings,
      onSubmit: _submit,
    );
  }
}
