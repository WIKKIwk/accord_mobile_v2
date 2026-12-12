import 'package:flutter/material.dart';

import 'package:mobile_scanner/mobile_scanner.dart';

import '../../scanner/reliable_scanner_session.dart';
import '../shell/app_shell.dart';
import 'reliable_mobile_scanner.dart';
import 'scan_status_pill.dart';
import 'scanner_torch_button.dart';

/// The caller owns the camera session, barcode interpretation and navigation.
class QrScannerPage extends StatelessWidget {
  const QrScannerPage({
    super.key,
    required this.title,
    required this.session,
    required this.onDetect,
    required this.cameraError,
    required this.unsupported,
    required this.turnOnLabel,
    required this.turnOffLabel,
    required this.status,
    required this.busy,
    this.action,
  });

  final String title;
  final ReliableScannerSession? session;
  final ValueChanged<BarcodeCapture> onDetect;
  final Widget cameraError;
  final Widget unsupported;
  final String turnOnLabel;
  final String turnOffLabel;
  final String status;
  final bool busy;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final camera = session;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final backgroundColor =
        camera != null ? Colors.black : scheme.surfaceContainerLow;
    final appBarTheme = theme.appBarTheme.copyWith(
      backgroundColor: backgroundColor,
      foregroundColor: camera != null ? Colors.white : scheme.onSurface,
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(
        color: camera != null ? Colors.white : scheme.onSurface,
        fontWeight: FontWeight.w800,
      ),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    );

    return Theme(
      data: theme.copyWith(appBarTheme: appBarTheme),
      child: AppShell(
        title: title,
        subtitle: '',
        nativeTopBar: true,
        nativeTitleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: camera != null ? Colors.white : scheme.onSurface,
          fontWeight: FontWeight.w800,
          fontSize: 24,
        ),
        backgroundColor: backgroundColor,
        contentPadding: EdgeInsets.zero,
        child: camera == null ? unsupported : _cameraView(camera),
      ),
    );
  }

  Widget _cameraView(ReliableScannerSession camera) {
    return Stack(
      children: [
        Positioned.fill(
          child: ReliableMobileScanner(
            session: camera,
            fit: BoxFit.cover,
            onDetect: onDetect,
            errorBuilder: (_, __) => cameraError,
            placeholderBuilder: (context) {
              return const ColoredBox(
                color: Colors.black,
                child: Center(child: CircularProgressIndicator()),
              );
            },
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.06),
                    Colors.black.withValues(alpha: 0.34),
                  ],
                  stops: const [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: Column(
              children: [
                const SizedBox(height: 68),
                Expanded(
                  child: _Viewfinder(
                    torch: ScannerTorchButton(
                      controller: camera.controller,
                      turnOnLabel: turnOnLabel,
                      turnOffLabel: turnOffLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ScanStatusPill(text: status, isBusy: busy),
                if (action != null) ...[
                  const SizedBox(height: 12),
                  action!,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Viewfinder extends StatelessWidget {
  const _Viewfinder({required this.torch});

  final Widget torch;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double frameWidth = (constraints.maxWidth * 0.78).clamp(
          220.0,
          320.0,
        );
        final double frameHeight = (constraints.maxHeight * 0.42).clamp(
          220.0,
          340.0,
        );
        return Center(
          child: Container(
            width: frameWidth,
            height: frameHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.88,
                ),
                width: 2.5,
              ),
              color: Colors.white.withValues(
                alpha: 0.04,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(
                        alpha: 0.78,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 12,
                  end: 12,
                  child: torch,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
