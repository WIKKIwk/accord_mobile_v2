import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';

class RawMaterialScannerGuide extends StatelessWidget {
  const RawMaterialScannerGuide({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: CustomPaint(
              key: const ValueKey('raw-material-scanner-grid'),
              size: const Size.square(260),
              painter: ScannerGridPainter(),
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.74),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.58),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Text(
                  context.l10n.productionText('worker.scanner.guide'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScannerGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final dimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.34);
    final brightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = Colors.white;
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.52);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(24)),
      dimPaint,
    );

    final third = size.width / 3;
    canvas
      ..drawLine(Offset(third, 0), Offset(third, size.height), gridPaint)
      ..drawLine(
        Offset(third * 2, 0),
        Offset(third * 2, size.height),
        gridPaint,
      )
      ..drawLine(Offset(0, third), Offset(size.width, third), gridPaint)
      ..drawLine(
        Offset(0, third * 2),
        Offset(size.width, third * 2),
        gridPaint,
      );

    const corner = 52.0;
    final radius = RRect.fromRectAndRadius(rect, const Radius.circular(24));
    canvas
      ..drawLine(radius.tlRadius.x == 0 ? Offset.zero : const Offset(24, 0),
          const Offset(corner, 0), brightPaint)
      ..drawLine(const Offset(0, 24), const Offset(0, corner), brightPaint)
      ..drawLine(
        Offset(size.width - corner, 0),
        Offset(size.width - 24, 0),
        brightPaint,
      )
      ..drawLine(
        Offset(size.width, 24),
        Offset(size.width, corner),
        brightPaint,
      )
      ..drawLine(
        Offset(0, size.height - corner),
        Offset(0, size.height - 24),
        brightPaint,
      )
      ..drawLine(
        Offset(24, size.height),
        Offset(corner, size.height),
        brightPaint,
      )
      ..drawLine(
        Offset(size.width - corner, size.height),
        Offset(size.width - 24, size.height),
        brightPaint,
      )
      ..drawLine(
        Offset(size.width, size.height - corner),
        Offset(size.width, size.height - 24),
        brightPaint,
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
