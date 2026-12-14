import 'package:material_ui/material_ui.dart';

/// Non-interactive contrast layer between a live camera and its controls.
class ScannerShade extends StatelessWidget {
  const ScannerShade({super.key, this.strong = false});

  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: strong ? 0.22 : 0.18),
                Colors.black.withValues(alpha: strong ? 0.04 : 0.06),
                Colors.black.withValues(alpha: strong ? 0.42 : 0.34),
              ],
              stops: [0.0, strong ? 0.50 : 0.52, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}
