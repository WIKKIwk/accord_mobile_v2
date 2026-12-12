import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import 'm3_segmented_list.dart';

class PreferenceOption extends StatelessWidget {
  const PreferenceOption({
    super.key,
    required this.index,
    required this.itemCount,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.swatches = const [],
    this.active = false,
  });

  final int index;
  final int itemCount;
  final String title;
  final String? subtitle;
  final List<Color> swatches;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final slot = M3SegmentedListGeometry.standaloneListSlotForIndex(
      index,
      itemCount,
    );
    final radius = M3SegmentedListGeometry.cornerRadiusForSlot(slot);
    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: radius,
      backgroundColor: active
          ? scheme.secondaryContainer.withValues(alpha: 0.9)
          : scheme.surfaceContainerHighest.withValues(alpha: 0.72),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: active
                          ? scheme.onSecondaryContainer
                          : scheme.onSurface,
                    ),
                  ),
                  if ((subtitle ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: active
                            ? scheme.onSecondaryContainer.withValues(
                                alpha: 0.74,
                              )
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            for (var i = 0; i < swatches.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Container(
                height: 14,
                width: 14,
                decoration: BoxDecoration(
                  color: swatches[i],
                  shape: BoxShape.circle,
                ),
              ),
            ],
            const SizedBox(width: 12),
            AnimatedContainer(
              duration: AppMotion.medium,
              curve: AppMotion.smooth,
              height: 24,
              width: 24,
              decoration: BoxDecoration(
                color: active ? scheme.primary : Colors.transparent,
                shape: BoxShape.circle,
                border:
                    active ? null : Border.all(color: scheme.outlineVariant),
              ),
              child: active
                  ? Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
