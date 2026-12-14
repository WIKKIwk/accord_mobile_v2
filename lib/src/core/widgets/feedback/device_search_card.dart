import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class DeviceSearchCard extends StatelessWidget {
  const DeviceSearchCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.leadingColor,
    this.outlined = false,
  });

  final String title;
  final String subtitle;
  final Widget leading;
  final Color leadingColor;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: outlined
            ? Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4))
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: leadingColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: leading,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UrduAwareText(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                UrduAwareText(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
