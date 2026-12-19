import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Draw only the internal lane boundaries. Solid borders separate output rolls.
class CutLaneDividers extends CustomPainter {
  const CutLaneDividers(this.widths, this.color);

  final List<int> widths;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (widths.length <= 1) return;
    final totalWidth = widths.fold(0, (sum, width) => sum + width);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    var offset = 0;
    for (var i = 0; i < widths.length - 1; i++) {
      offset += widths[i];
      final x = size.width * offset / totalWidth;
      for (var y = 3.0; y < size.height - 2; y += 7) {
        canvas.drawLine(
            Offset(x, y), Offset(x, math.min(y + 4, size.height - 2)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(CutLaneDividers oldDelegate) =>
      oldDelegate.color != color || oldDelegate.widths != widths;
}
