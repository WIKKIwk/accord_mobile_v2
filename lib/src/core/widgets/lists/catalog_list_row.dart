import 'package:material_ui/material_ui.dart';

import '../../theme/theme_controller.dart';
import 'm3_segmented_list.dart';
import '../cards/summary_card.dart';

class CatalogListRow extends StatelessWidget {
  const CatalogListRow({
    super.key,
    required this.slot,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.backgroundColor,
    this.addLeadingGap = true,
    this.iconTint,
    this.onTap,
    this.onLongPress,
    this.onIconTap,
    this.iconTooltip,
    this.value = '',
    this.titleMaxLines = 1,
    this.subtitleMaxLines = 1,
  });

  final M3SegmentVerticalSlot slot;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color? backgroundColor;

  /// Let a mixed list provide its own spacing between different row widgets.
  final bool addLeadingGap;
  final Color? iconTint;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onIconTap;
  final String? iconTooltip;
  final String value;
  final int titleMaxLines;
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badge = SizedBox.square(
      dimension: 30,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: iconTint?.withValues(alpha: 0.18) ?? scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 16,
          color: iconTint ?? scheme.onSecondaryContainer,
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
        top: addLeadingGap && slot != M3SegmentVerticalSlot.top
            ? M3SegmentedListGeometry.gap
            : 0,
      ),
      child: SummaryCard(
        slot: slot,
        cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
        onTap: onTap,
        onLongPress: onLongPress,
        backgroundColor: backgroundColor ?? scheme.surfaceContainerLowest,
        fixedHeight: titleMaxLines == 1 && subtitleMaxLines == 1 ? 61 : null,
        minHeight: 61,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
        value: value,
        valueStyle: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        showChevron: false,
        // Keep the action button's width while its callback is disabled.
        leading: onIconTap == null && iconTooltip == null
            ? badge
            : IconButton(
                tooltip: iconTooltip,
                padding: EdgeInsets.zero,
                onPressed: onIconTap,
                icon: badge,
              ),
        title: title,
        subtitle: subtitle,
        titleMaxLines: titleMaxLines,
        subtitleMaxLines: subtitleMaxLines,
        titleStyle: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        subtitleStyle: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          height: 1.05,
        ),
        elevation:
            ThemeController.instance.variant == AppThemeVariant.white ? 1 : 0,
      ),
    );
  }
}
