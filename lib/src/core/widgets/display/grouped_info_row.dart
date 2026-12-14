import 'package:material_ui/material_ui.dart';

import '../lists/m3_segmented_list.dart';

class GroupedInfoRow extends StatelessWidget {
  const GroupedInfoRow({
    super.key,
    required this.label,
    required this.value,
    required this.isFirst,
    required this.isLast,
    this.horizontalPadding = 18,
    this.compact = false,
  });

  final String label;
  final String value;
  final bool isFirst;
  final bool isLast;
  final double horizontalPadding;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: M3SegmentedListGeometry.groupedRowRadius(
          isFirst: isFirst,
          isLast: isLast,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: compact ? 6 : 16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: compact ? 2 : 1,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            fit: compact ? FlexFit.tight : FlexFit.loose,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: compact
                  ? theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    )
                  : theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}
