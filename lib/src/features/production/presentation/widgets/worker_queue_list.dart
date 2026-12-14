import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';

typedef WorkerQueueRowBuilder<T> = Widget Function(
    BuildContext context, T item, int index, M3SegmentVerticalSlot slot);

class WorkerQueueList<T> extends StatelessWidget {
  const WorkerQueueList({
    super.key,
    required this.scrollKey,
    required this.items,
    required this.itemId,
    required this.rowBuilder,
    required this.emptyMessage,
    required this.bottomPadding,
    this.heading,
    this.physics,
  });

  final Key scrollKey;
  final List<T> items;
  final String Function(T item) itemId;
  final WorkerQueueRowBuilder<T> rowBuilder;
  final String emptyMessage;
  final double bottomPadding;
  final String? heading;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final keys = [for (final item in items) ValueKey(itemId(item))];
    final indexByKey = {
      for (final (index, key) in keys.indexed) key: index,
    };
    return ColoredBox(
      color: AppTheme.shellStart(context),
      child: CustomScrollView(
        key: scrollKey,
        physics: physics,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, bottomPadding),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (heading case final label?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                      child: Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 120, 24, 0),
                      child: Text(
                        emptyMessage,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        key: keys[index],
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : M3SegmentedListGeometry.gap,
                        ),
                        child: rowBuilder(
                          context,
                          items[index],
                          index,
                          M3SegmentedListGeometry.standaloneListSlotForIndex(
                            index,
                            items.length,
                          ),
                        ),
                      ),
                      childCount: items.length,
                      findChildIndexCallback: (key) => indexByKey[key],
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
