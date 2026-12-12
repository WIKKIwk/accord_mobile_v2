import 'package:flutter/material.dart';

import 'm3_segmented_list.dart';

class MenuActionRow extends StatelessWidget {
  const MenuActionRow({
    super.key,
    required this.slot,
    required this.title,
    required this.onTap,
    this.icon,
    this.backgroundColor,
  })  : leading = null,
        subtitle = null,
        subtitleColor = null;

  const MenuActionRow.withSubtitle({
    super.key,
    required this.slot,
    required this.title,
    required String subtitle,
    required Widget leading,
    required this.onTap,
    this.subtitleColor,
    this.backgroundColor,
  })  : icon = null,
        subtitle = subtitle,
        leading = leading;

  final M3SegmentVerticalSlot slot;
  final String title;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? backgroundColor;
  final Widget? leading;
  final String? subtitle;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final multiline = subtitle != null;
    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: !multiline && slot == M3SegmentVerticalSlot.middle
          ? M3SegmentedListGeometry.cornerMiddle
          : M3SegmentedListGeometry.cornerLarge,
      backgroundColor: backgroundColor ?? scheme.surfaceContainerLowest,
      onTap: onTap,
      child: Padding(
        padding: multiline
            ? const EdgeInsetsDirectional.fromSTEB(16, 16, 12, 16)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            if (leading != null || icon != null) ...[
              leading ?? Icon(icon, size: 23, color: scheme.onSurfaceVariant),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: !multiline
                  ? Text(title, style: theme.textTheme.titleMedium)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: subtitleColor ?? scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: multiline ? null : 22,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
