import 'package:material_ui/material_ui.dart';

const appPillActionButtonStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size.fromHeight(50)),
  shape: WidgetStatePropertyAll(StadiumBorder()),
);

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
