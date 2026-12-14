import 'package:material_ui/material_ui.dart';

/// Standard two-line content between a list row's leading and trailing controls.
class RowText extends StatelessWidget {
  const RowText({
    super.key,
    required this.title,
    required this.subtitle,
    this.spacing = 4,
  });

  final String title;
  final String subtitle;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleMedium),
        SizedBox(height: spacing),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
