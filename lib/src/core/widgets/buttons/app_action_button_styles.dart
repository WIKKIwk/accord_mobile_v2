import '../feedback/spring_pressable.dart';
import 'package:material_ui/material_ui.dart';

const appPillActionButtonStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size.fromHeight(50)),
  shape: WidgetStatePropertyAll(StadiumBorder()),
);

/// Full-width tonal pill button matching the navigation drawer's sign-out action.
class AppPillTonalButton extends StatelessWidget {
  const AppPillTonalButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SpringPressable(
      enabled: onPressed != null,
      child: FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: appPillActionButtonStyle,
      ),
    );
  }
}

ButtonStyle appFilledActionButtonStyle({double borderRadius = 14}) {
  return FilledButton.styleFrom(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    minimumSize: const Size(0, 54),
  );
}

ButtonStyle appOutlinedActionButtonStyle({double borderRadius = 14}) {
  return OutlinedButton.styleFrom(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    minimumSize: const Size(0, 54),
  );
}

ButtonStyle appCompactActionButtonStyle(TextTheme textTheme) {
  return FilledButton.styleFrom(
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    textStyle: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
  );
}
