import 'package:material_ui/material_ui.dart';

import '../feedback/spring_pressable.dart';

class SwitcherAddButton extends StatelessWidget {
  const SwitcherAddButton({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.side,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final BorderSide? side;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SpringPressable(
        enabled: onPressed != null,
        child: FilledButton.icon(
          key: buttonKey,
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            side: side,
            minimumSize: const Size(double.infinity, 64),
            padding: const EdgeInsets.symmetric(
              vertical: 20,
              horizontal: 24,
            ),
            textStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            iconSize: 22,
          ),
          icon: Icon(icon),
          label: Text(label),
        ),
      ),
    );
  }
}
