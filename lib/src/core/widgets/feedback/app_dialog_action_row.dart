import 'package:material_ui/material_ui.dart';

import '../buttons/app_action_button_styles.dart';

class AppDialogActionRow extends StatelessWidget {
  const AppDialogActionRow({
    super.key,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.buttonRadius = 14,
    this.gap = 12,
    this.vertical = false,
  })  : _destructive = false,
        confirmKey = null;

  /// Stack the cancel action first and apply the theme's error color to confirm.
  const AppDialogActionRow.destructive({
    super.key,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.confirmKey,
  })  : _destructive = true,
        buttonRadius = 14,
        gap = 8,
        vertical = true;

  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback? onConfirm;
  final double buttonRadius;
  final double gap;
  final bool vertical;
  final bool _destructive;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    final cancelButton = OutlinedButton(
      style: _destructive
          ? null
          : appOutlinedActionButtonStyle(borderRadius: buttonRadius),
      onPressed: onCancel,
      child: Text(cancelLabel),
    );
    final confirmButton = FilledButton(
      key: confirmKey,
      style: _destructive
          ? FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error)
          : appFilledActionButtonStyle(borderRadius: buttonRadius),
      onPressed: onConfirm,
      child: Text(confirmLabel),
    );
    if (vertical) {
      return Column(
        mainAxisSize: _destructive ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _destructive ? cancelButton : confirmButton,
          SizedBox(height: gap),
          _destructive ? confirmButton : cancelButton,
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: cancelButton,
        ),
        SizedBox(width: gap),
        Expanded(
          child: confirmButton,
        ),
      ],
    );
  }
}
