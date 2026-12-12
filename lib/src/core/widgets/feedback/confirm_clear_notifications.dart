import 'package:flutter/widgets.dart';

import '../../localization/app_localizations.dart';
import 'm3_confirm_dialog.dart';

Future<bool> confirmClearNotifications(BuildContext context) async {
  final l10n = context.l10n;
  return await showM3ConfirmDialog(
        context: context,
        title: l10n.clearTitle,
        message: l10n.clearAllNotificationsPrompt,
        cancelLabel: l10n.no,
        confirmLabel: l10n.yes,
      ) ==
      true;
}
