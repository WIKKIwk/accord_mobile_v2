import 'package:material_ui/material_ui.dart';

class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    super.key,
    required this.label,
    this.background,
    this.foreground,
    this.textStyle,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.maxLines,
  });

  final String label;
  final Color? background;
  final Color? foreground;
  final TextStyle? textStyle;
  final EdgeInsetsGeometry padding;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = textStyle ??
        theme.textTheme.bodySmall?.copyWith(
          color: colors.onSecondaryContainer,
          fontWeight: FontWeight.w700,
        );
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background ?? colors.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: style?.copyWith(color: foreground),
      ),
    );
  }
}
