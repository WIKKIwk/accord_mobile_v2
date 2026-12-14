import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';

Future<void> showMissingWipQrDialog(BuildContext context) {
  final l10n = context.l10n;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.productionText('worker.daily.wip_qr_missing')),
      content: Text(l10n.productionText('worker.daily.wip_qr_missing.body')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.productionText('worker.action.close')),
        ),
      ],
    ),
  );
}
