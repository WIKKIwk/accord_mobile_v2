import 'package:material_ui/material_ui.dart';

import 'm3_segmented_list.dart';

class EmptyListCard extends StatelessWidget {
  const EmptyListCard({
    super.key,
    required this.text,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    this.textAlign = TextAlign.center,
    this.textStyle,
  });

  final String text;
  final EdgeInsetsGeometry padding;
  final TextAlign? textAlign;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return M3SegmentFilledSurface(
      slot: M3SegmentVerticalSlot.top,
      cornerRadius: M3SegmentedListGeometry.cornerLarge,
      backgroundColor: scheme.surfaceContainerLowest,
      child: Padding(
        padding: padding,
        child: Text(
          text,
          textAlign: textAlign,
          style: textStyle ??
              Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
        ),
      ),
    );
  }
}
