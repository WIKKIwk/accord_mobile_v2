import 'package:material_ui/material_ui.dart';

class ProductionOrdersTabBar extends StatelessWidget {
  const ProductionOrdersTabBar({
    super.key,
    required this.controller,
    required this.labels,
    this.onTap,
    this.isScrollable = false,
  });

  final TabController controller;
  final Iterable<String> labels;
  final ValueChanged<int>? onTap;
  final bool isScrollable;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: TabBar(
          controller: controller,
          onTap: onTap,
          isScrollable: isScrollable,
          tabAlignment: isScrollable ? TabAlignment.start : null,
          tabs: [for (final label in labels) Tab(height: 38, text: label)],
        ),
      );
}
