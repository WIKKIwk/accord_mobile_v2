import 'dart:ui';

import 'package:material_ui/material_ui.dart';

const m3DialogInsetPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 24);
const double m3DialogMaxWidth = 420;

({ButtonStyle cancel, ButtonStyle confirm}) m3ConfirmDialogActionStyles({
  required BuildContext context,
  bool destructive = false,
  double buttonRadius = 20,
  Color? confirmBackgroundColor,
  Color? confirmForegroundColor,
}) {
  final scheme = Theme.of(context).colorScheme;
  return (
    confirm: FilledButton.styleFrom(
      backgroundColor: destructive
          ? scheme.errorContainer
          : confirmBackgroundColor ?? scheme.primaryContainer,
      foregroundColor: destructive
          ? scheme.onErrorContainer
          : confirmForegroundColor ?? scheme.onPrimaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
    ),
    cancel: OutlinedButton.styleFrom(
      backgroundColor: scheme.surfaceContainerLow,
      foregroundColor: scheme.onSurface,
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.95)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
    ),
  );
}

Future<bool?> showM3ConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  bool blurBackground = false,
  double dialogRadius = 28,
  double buttonRadius = 20,
  Color? confirmBackgroundColor,
  Color? confirmForegroundColor,
  bool verticalActions = false,
  Key? confirmButtonKey,
  Key? cancelButtonKey,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: blurBackground ? Colors.black.withValues(alpha: 0.28) : null,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final scheme = theme.colorScheme;
      final actionStyles = m3ConfirmDialogActionStyles(
        context: dialogContext,
        destructive: destructive,
        buttonRadius: buttonRadius,
        confirmBackgroundColor: confirmBackgroundColor,
        confirmForegroundColor: confirmForegroundColor,
      );

      final cancelButton = OutlinedButton(
        key: cancelButtonKey,
        style: actionStyles.cancel,
        onPressed: () => Navigator.of(dialogContext).pop(false),
        child: Text(cancelLabel),
      );
      final confirmButton = FilledButton(
        key: confirmButtonKey,
        onPressed: () => Navigator.of(dialogContext).pop(true),
        style: actionStyles.confirm,
        child: Text(confirmLabel),
      );
      final actions = verticalActions
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                confirmButton,
                const SizedBox(height: 10),
                cancelButton,
              ],
            )
          : Row(
              children: [
                Expanded(child: cancelButton),
                const SizedBox(width: 12),
                Expanded(child: confirmButton),
              ],
            );

      Widget dialog = Dialog(
        insetPadding: m3DialogInsetPadding,
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogRadius),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: verticalActions ? 320 : 0,
            maxWidth: m3DialogMaxWidth,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 10),
                Text(
                  message,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                actions,
              ],
            ),
          ),
        ),
      );

      if (blurBackground) {
        dialog = BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: dialog,
        );
      }

      return dialog;
    },
  );
}
