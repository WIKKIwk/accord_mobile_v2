import 'package:material_ui/material_ui.dart';

import 'm3_segmented_list.dart';

class AppSegmentSurfaceCard extends StatelessWidget {
  const AppSegmentSurfaceCard({
    super.key,
    required this.child,
    this.slot,
    this.padding = const EdgeInsets.fromLTRB(14, 14, 14, 14),
    this.backgroundColor,
    this.elevation = 2,
    this.shadowColor,
    this.onTap,
  });

  final Widget child;
  final M3SegmentVerticalSlot? slot;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final double elevation;
  final Color? shadowColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedSlot = slot ?? M3SegmentVerticalSlot.top;
    final radius = M3SegmentedListGeometry.borderRadius(
      resolvedSlot,
      slot == null
          ? M3SegmentedListGeometry.cornerLarge
          : M3SegmentedListGeometry.cornerRadiusForSlot(resolvedSlot),
    );

    final paddedChild = Padding(padding: padding, child: child);

    return Material(
      color: backgroundColor ?? scheme.surface,
      elevation: elevation,
      shadowColor: shadowColor ?? scheme.shadow.withValues(alpha: 0.16),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? paddedChild
          : InkWell(onTap: onTap, borderRadius: radius, child: paddedChild),
    );
  }
}
