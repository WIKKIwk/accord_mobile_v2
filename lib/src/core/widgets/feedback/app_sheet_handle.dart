import 'package:flutter/material.dart';

/// Drag indicator for bottom sheets. Pass [centered] false inside a
/// parent that already centers its children.
class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({
    super.key,
    this.width = 38,
    this.height = 4,
    this.color,
    this.centered = true,
  });

  final double width;
  final double height;
  final Color? color;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(99),
      ),
    );
    return centered ? Center(child: bar) : bar;
  }
}
