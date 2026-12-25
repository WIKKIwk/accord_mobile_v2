import '../navigation/native_back_button.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../localization/app_localizations.dart';
import '../../localization/urdu_aware_text.dart';
import '../../scanner/raw_material_barcode.dart';
import '../../scanner/reliable_scanner_session.dart';
import 'reliable_mobile_scanner.dart';
import '../../scanner/scanner_support.dart';
import 'raw_material_scanner_guide.dart';

Future<String?> showRawMaterialScanDialog(
  BuildContext context, {
  String title = '',
  String manualLabel = '',
  bool Function(String)? acceptCameraCode,
}) {
  final l10n = context.l10n;
  return showDialog<String>(
    context: context,
    useSafeArea: false,
    builder: (_) => RawMaterialScanDialog(
      acceptCameraCode: acceptCameraCode,
      title: title.trim().isEmpty
          ? l10n.productionText('worker.material.scanner.title')
          : title,
      manualLabel: manualLabel.trim().isEmpty
          ? l10n.productionText('worker.material.scanner.manual')
          : manualLabel,
    ),
  );
}

class RawMaterialScanDialog extends StatefulWidget {
  const RawMaterialScanDialog({
    super.key,
    this.title = '',
    this.manualLabel = '',
    this.acceptCameraCode,
  });

  final String title;
  final String manualLabel;
  final bool Function(String)? acceptCameraCode;

  @override
  State<RawMaterialScanDialog> createState() => _RawMaterialScanDialogState();
}

class _RawMaterialScanDialogState extends State<RawMaterialScanDialog> {
  final _manualController = TextEditingController();
  ReliableScannerSession? _scannerSession;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (supportsLiveScanner) {
      _scannerSession = ReliableScannerSession(
        autoZoom: true,
        cameraResolution: const Size(1920, 1080),
        lensType: CameraLensType.normal,
        facing: CameraFacing.back,
        // This dialog closes after the first valid barcode. Keep retrying
        // frames until the Dart callback accepts it, instead of letting the
        // native no-duplicates gate consume a frame before scanWindow or the
        // listener is ready.
        detectionSpeed: DetectionSpeed.normal,
        formats: const [BarcodeFormat.qrCode, BarcodeFormat.dataMatrix],
      );
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    final session = _scannerSession;
    if (session != null) {
      unawaited(session.dispose());
    }
    super.dispose();
  }

  void _complete(String rawValue) {
    if (_done) {
      return;
    }
    final barcode = rawMaterialBarcodeFromQr(rawValue);
    if (barcode.isEmpty) {
      return;
    }
    _done = true;
    Navigator.of(context).pop(barcode);
  }

  void _detect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = (barcode.rawValue ?? barcode.displayValue ?? '').trim();
      if (value.isNotEmpty && (widget.acceptCameraCode?.call(value) ?? true)) {
        _complete(value);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = _scannerSession;
    final title = widget.title.trim().isEmpty
        ? context.l10n.productionText('worker.material.scanner.title')
        : widget.title;
    final manualLabel = widget.manualLabel.trim().isEmpty
        ? context.l10n.productionText('worker.material.scanner.manual')
        : widget.manualLabel;
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(leading: NativeBackButtonSlot.implied(context), title: Text(title)),
        body: Column(
          children: [
            Expanded(
              child: session == null
                  ? Center(
                      child: Text(
                        context.l10n.productionText(
                          'worker.scanner.unavailable',
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final shortest = math.min(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final guideSize = shortest.clamp(220.0, 340.0);
                        final scanWindow = Rect.fromCenter(
                          center: Offset(
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                          ),
                          width: guideSize,
                          height: guideSize,
                        );
                        return ReliableMobileScanner(
                          session: session,
                          fit: BoxFit.cover,
                          scanWindow: scanWindow,
                          tapToFocus: true,
                          onDetect: _detect,
                          overlayBuilder: (context, _) =>
                              const RawMaterialScannerGuide(),
                        );
                      },
                    ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualController,
                          decoration: InputDecoration(
                            labelText: manualLabel,
                            border: const OutlineInputBorder(),
                          ),
                          textInputAction: TextInputAction.done,
                          onSubmitted: _complete,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 92,
                        child: FilledButton.icon(
                          onPressed: () => _complete(_manualController.text),
                          icon: const Icon(Icons.check_rounded),
                          label: UrduAwareText(
                            'OK',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
