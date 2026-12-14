import 'package:material_ui/material_ui.dart';

/// Drag indicator for bottom sheets. Pass [centered] false inside a
/// parent that already centers its children.
class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({
    super.key,
    this.width = 38,
    this.height = 4,
    this.cornerRadius = 99,
    this.color,
    this.centered = true,
  });

  final double width;
  final double height;
  final double cornerRadius;
  final Color? color;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(cornerRadius),
      ),
    );
    return centered ? Center(child: bar) : bar;
  }
}
