import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

/// Primary stadium-shaped filled action button using the theme's
/// `filledButtonTheme` (56px height, primary fill) with an optional leading
/// [icon].
class AppPillButton extends StatelessWidget {
  const AppPillButton({
    super.key,
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.icon,
    this.minimumHeight,
    this.localizeLabel = false,
  });

  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? minimumHeight;
  final bool localizeLabel;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      shape: const StadiumBorder(),
      minimumSize:
          minimumHeight == null ? null : Size.fromHeight(minimumHeight!),
    );
    final Widget text = localizeLabel ? UrduAwareText(label) : Text(label);
    if (icon != null) {
      return FilledButton.icon(
        key: buttonKey,
        style: style,
        onPressed: onPressed,
        icon: Icon(icon),
        label: text,
      );
    }
    return FilledButton(
      key: buttonKey,
      style: style,
      onPressed: onPressed,
      child: text,
    );
  }
}
