import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class LabeledMetric extends StatelessWidget {
  const LabeledMetric({
    super.key,
    required this.label,
    required this.value,
    this.foreground,
    this.compact = false,
  });

  final String label;
  final String value;
  final Color? foreground;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = foreground ?? theme.colorScheme.onSurface;
    final style =
        compact ? theme.textTheme.labelSmall : theme.textTheme.labelLarge;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(compact ? 999 : 12),
      ),
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: UrduAwareText(
          '$label: $value',
          style: style?.copyWith(
            color: color,
            fontWeight: compact ? FontWeight.w700 : FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
