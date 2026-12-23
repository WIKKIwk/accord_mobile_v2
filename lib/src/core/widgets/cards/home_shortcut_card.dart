import 'package:material_ui/material_ui.dart';

import '../lists/m3_segmented_list.dart';
import 'summary_card.dart';

class HomeShortcutCard extends StatelessWidget {
  const HomeShortcutCard({
    super.key,
    required this.index,
    required this.count,
    required this.title,
    required this.onTap,
    this.titleMaxLines = 2,
  });

  final int index;
  final int count;
  final String title;
  final VoidCallback onTap;
  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    final slot =
        M3SegmentedListGeometry.standaloneListSlotForIndex(index, count);
    return SummaryCard(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      title: title,
      titleMaxLines: titleMaxLines,
      value: '',
      onTap: onTap,
      elevation: 4,
    );
  }
}
