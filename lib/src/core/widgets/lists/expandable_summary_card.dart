import 'package:material_ui/material_ui.dart';

import 'app_segment_surface_card.dart';
import 'expandable_section_header.dart';
import 'm3_segmented_list.dart';

class ExpandableSummaryCard extends StatelessWidget {
  const ExpandableSummaryCard({
    super.key,
    required this.slot,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.expanded,
    required this.onExpandedChanged,
    required this.detailsBuilder,
    this.subtitleMaxLines = 2,
    this.backgroundColor,
    this.iconColor,
    this.iconBackground,
    this.compact = false,
  });

  final M3SegmentVerticalSlot slot;
  final IconData icon;
  final String title;
  final String subtitle;
  final int subtitleMaxLines;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final WidgetBuilder detailsBuilder;
  final Color? backgroundColor;
  final Color? iconColor;
  final Color? iconBackground;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppSegmentSurfaceCard(
      slot: slot,
      padding: EdgeInsets.zero,
      backgroundColor: backgroundColor ?? scheme.surfaceContainerLowest,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExpandableSectionHeader(
            expanded: expanded,
            onTap: () => onExpandedChanged(!expanded),
            title: title,
            subtitle: subtitle,
            subtitleMaxLines: subtitleMaxLines,
            titleStyle: compact
                ? theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800)
                : null,
            subtitleStyle: compact
                ? theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant, height: 1.15)
                : null,
            leading: SizedBox.square(
              dimension: 30,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: iconBackground ?? scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(compact ? 15 : 8),
                ),
                child: Icon(
                  icon,
                  size: compact ? 18 : 16,
                  color: iconColor ?? scheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded ? detailsBuilder(context) : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
