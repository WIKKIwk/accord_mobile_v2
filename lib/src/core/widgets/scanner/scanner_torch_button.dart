import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ScannerTorchButton extends StatelessWidget {
  const ScannerTorchButton({
    super.key,
    required this.controller,
    required String turnOnLabel,
    required String turnOffLabel,
  })  : _turnOnLabel = turnOnLabel,
        _turnOffLabel = turnOffLabel;

  const ScannerTorchButton.tonal({
    super.key,
    required this.controller,
  })  : _turnOnLabel = null,
        _turnOffLabel = null;

  final MobileScannerController controller;
  final String? _turnOnLabel;
  final String? _turnOffLabel;

  Future<void> _toggleTorch() async {
    try {
      await controller.toggleTorch();
    } catch (_) {
      // Torch availability is device-specific; the button is best-effort.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: controller,
      builder: (context, state, child) {
        if (!state.isInitialized ||
            !state.isRunning ||
            state.torchState == TorchState.unavailable) {
          return const SizedBox.shrink();
        }

        final enabled = state.torchState == TorchState.on;
        final label = enabled ? _turnOffLabel : _turnOnLabel;
        if (label == null) {
          return IconButton.filledTonal(
            onPressed: _toggleTorch,
            icon: Icon(
                enabled ? Icons.flash_on_rounded : Icons.flash_off_rounded),
          );
        }
        return Tooltip(
          message: label,
          child: Material(
            color: enabled
                ? Colors.white.withValues(alpha: 0.92)
                : Colors.black.withValues(alpha: 0.42),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _toggleTorch,
              child: SizedBox.square(
                dimension: 46,
                child: Icon(
                  enabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: enabled ? Colors.black : Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
