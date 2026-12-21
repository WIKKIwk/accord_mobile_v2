import 'package:material_ui/material_ui.dart';

class ProductionOrdersTabBar extends StatelessWidget {
  const ProductionOrdersTabBar({
    super.key,
    required this.controller,
    required this.labels,
    this.onTap,
    this.isScrollable = false,
    this.fitLabels = false,
  });

  final TabController controller;
  final Iterable<String> labels;
  final ValueChanged<int>? onTap;
  final bool isScrollable;
  final bool fitLabels;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: TabBar(
          controller: controller,
          onTap: onTap,
          isScrollable: isScrollable,
          tabAlignment: isScrollable ? TabAlignment.start : null,
          labelPadding:
              fitLabels ? const EdgeInsets.symmetric(horizontal: 4) : null,
          tabs: [
            for (final label in labels)
              if (fitLabels)
                Tab(
                  height: 38,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, softWrap: false),
                  ),
                )
              else
                Tab(height: 38, text: label),
          ],
        ),
      );
}
