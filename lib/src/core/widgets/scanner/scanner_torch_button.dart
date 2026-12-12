import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ScannerTorchButton extends StatelessWidget {
  const ScannerTorchButton({
    super.key,
    required this.controller,
    required this.turnOnLabel,
    required this.turnOffLabel,
  });

  final MobileScannerController controller;
  final String turnOnLabel;
  final String turnOffLabel;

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
        return Tooltip(
          message: enabled ? turnOffLabel : turnOnLabel,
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
