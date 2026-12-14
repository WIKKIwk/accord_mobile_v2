import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../localization/app_localizations.dart';
import '../../scanner/barcode_value.dart';
import '../../scanner/reliable_scanner_session.dart';
import 'reliable_mobile_scanner.dart';
import '../../scanner/scanner_support.dart';
import '../../theme/app_motion.dart';
import 'raw_material_scanner_guide.dart';

enum ProductionQuickScanFeedback { none, accepted, rejected }

enum ProductionQuickScanHighlight { none, materials, qolips }

const productionQuickScanAcceptedCardColor = Color(0xFFCBFEBC);
const _quickScannerRejectedCardColor = Color(0xFFF23544);

class ProductionQuickScannerPanel extends StatefulWidget {
  const ProductionQuickScannerPanel({
    super.key,
    required this.onCodeDetected,
    required this.statusText,
    this.busy = false,
    this.allowConcurrentDetections = false,
    this.allowManualEntry = true,
    this.feedback,
  });

  final Future<void> Function(String rawValue) onCodeDetected;
  final String statusText;
  final bool busy;
  final bool allowConcurrentDetections;
  final bool allowManualEntry;
  final ProductionQuickScanFeedback? feedback;

  @override
  State<ProductionQuickScannerPanel> createState() =>
      _ProductionQuickScannerPanelState();
}

class _ProductionQuickScannerPanelState
    extends State<ProductionQuickScannerPanel> {
  ReliableScannerSession? _scannerSession;
  final _manualController = TextEditingController();
  int _activeDetections = 0;
  bool _manualEntryVisible = false;
  bool _cameraReady = false;

  bool get _processing => _activeDetections > 0;

  @override
  void initState() {
    super.initState();
    if (supportsLiveScanner) {
      final session = ReliableScannerSession(
        autoZoom: false,
        facing: CameraFacing.back,
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const [BarcodeFormat.qrCode, BarcodeFormat.dataMatrix],
      );
      _scannerSession = session;
      session.addListener(_syncScannerPhase);
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    final session = _scannerSession;
    if (session != null) {
      session.removeListener(_syncScannerPhase);
      unawaited(session.dispose());
    }
    super.dispose();
  }

  void _syncScannerPhase() {
    final phase = _scannerSession?.phase;
    final cameraReady = phase == ReliableScannerPhase.running ||
        phase == ReliableScannerPhase.error;
    if (!mounted || _cameraReady == cameraReady) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      // Scanner lifecycle notifications can arrive while its child mounts or
      // stops for a status dialog. Update the parent after that build ends.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncScannerPhase();
      });
      return;
    }
    setState(() => _cameraReady = cameraReady);
  }

  Future<void> _handleDetect(BarcodeCapture capture) async {
    if (!widget.allowConcurrentDetections && (_processing || widget.busy)) {
      return;
    }
    final rawValue = firstBarcodeValue(capture);
    if (rawValue.isEmpty) {
      return;
    }

    final operation = _handleDetectedValue(rawValue);
    if (widget.allowConcurrentDetections) {
      unawaited(operation);
      return;
    }
    await operation;
  }

  Future<void> _handleDetectedValue(String rawValue) async {
    if (!mounted) {
      return;
    }
    setState(() => _activeDetections += 1);
    unawaited(HapticFeedback.mediumImpact());
    try {
      await widget.onCodeDetected(rawValue);
    } finally {
      if (mounted) {
        setState(() {
          _activeDetections = _activeDetections > 0 ? _activeDetections - 1 : 0;
        });
      }
    }
  }

  void _submitManualValue() {
    final value = _manualController.text.trim();
    if (value.isEmpty || _processing) {
      return;
    }
    unawaited(_handleManualValue(value));
  }

  Future<void> _handleManualValue(String value) async {
    if (!mounted) {
      return;
    }
    setState(() => _activeDetections += 1);
    try {
      await widget.onCodeDetected(value);
      if (mounted) _manualController.clear();
    } finally {
      if (mounted) {
        setState(() {
          _activeDetections = _activeDetections > 0 ? _activeDetections - 1 : 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = _scannerSession;
    final cardColor = switch (widget.feedback) {
      ProductionQuickScanFeedback.accepted =>
        productionQuickScanAcceptedCardColor,
      ProductionQuickScanFeedback.rejected => _quickScannerRejectedCardColor,
      _ => scheme.surface,
    };

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: cardColor),
      duration:
          widget.feedback == null ? const Duration(seconds: 2) : Duration.zero,
      curve: Curves.easeOut,
      builder: (context, animatedColor, child) {
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          color: animatedColor ?? scheme.surface,
          child: child,
        );
      },
      child: Column(
        children: [
          SizedBox(
            height: 248,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (session == null)
                  const _QuickScannerUnavailableView()
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final frameSize = math.min(
                        constraints.maxWidth,
                        218.0,
                      );
                      return Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: SizedBox.square(
                            dimension: frameSize,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AnimatedOpacity(
                                    opacity: _cameraReady ? 1 : 0,
                                    duration: AppMotion.fast,
                                    curve: AppMotion.standardDecelerate,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ReliableMobileScanner(
                                          session: session,
                                          fit: BoxFit.cover,
                                          tapToFocus: false,
                                          onDetect: _handleDetect,
                                          errorBuilder: (context, error) =>
                                              const _QuickScannerUnavailableView(),
                                        ),
                                        IgnorePointer(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              CustomPaint(
                                                painter:
                                                    ScannerGridPainter(),
                                              ),
                                              Align(
                                                alignment:
                                                    Alignment.bottomCenter,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 12,
                                                  ),
                                                  child: _QuickScannerStatus(
                                                    text: _processing ||
                                                            widget.busy
                                                        ? context.l10n
                                                            .productionText(
                                                            'worker.scanner.checking',
                                                          )
                                                        : widget.statusText,
                                                    busy: _processing ||
                                                        widget.busy,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!_cameraReady)
                                    ColoredBox(
                                      color: scheme.surfaceContainerHighest,
                                      child: Center(
                                        child: Icon(
                                          Icons.qr_code_scanner_rounded,
                                          color: scheme.primary,
                                          size: 32,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                if (widget.allowManualEntry)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        key: const ValueKey(
                          'production-quick-scanner-manual-toggle',
                        ),
                        tooltip: _manualEntryVisible
                            ? context.l10n.productionText(
                                'worker.scanner.manual.hide',
                              )
                            : context.l10n.productionText(
                                'worker.scanner.manual.show',
                              ),
                        onPressed: () {
                          setState(() {
                            _manualEntryVisible = !_manualEntryVisible;
                          });
                        },
                        color: scheme.onPrimary,
                        icon: AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.standardDecelerate,
                          switchOutCurve: AppMotion.standardAccelerate,
                          child: Icon(
                            _manualEntryVisible
                                ? Icons.close_rounded
                                : Icons.edit_rounded,
                            key: ValueKey(
                              _manualEntryVisible
                                  ? 'manual-close'
                                  : 'manual-edit',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            key: const ValueKey('production-quick-scanner-manual-motion'),
            duration: AppMotion.medium,
            curve: AppMotion.standardDecelerate,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              switchInCurve: AppMotion.standardDecelerate,
              switchOutCurve: AppMotion.standardAccelerate,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  sizeFactor: animation,
                  alignment: AlignmentDirectional.topStart,
                  child: child,
                ),
              ),
              child: widget.allowManualEntry && _manualEntryVisible
                  ? ColoredBox(
                      key: const ValueKey(
                          'production-quick-scanner-manual-visible'),
                      color: Colors.transparent,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey(
                                  'production-quick-scanner-manual',
                                ),
                                controller: _manualController,
                                enabled: !_processing && !widget.busy,
                                decoration: InputDecoration(
                                  labelText: context.l10n.productionText(
                                    'worker.scanner.manual.label',
                                  ),
                                  isDense: true,
                                  border: const OutlineInputBorder(),
                                ),
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submitManualValue(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              tooltip: context.l10n.productionText(
                                'worker.scanner.accept',
                              ),
                              onPressed: _processing || widget.busy
                                  ? null
                                  : _submitManualValue,
                              icon: AnimatedSwitcher(
                                duration: AppMotion.fast,
                                child: _processing || widget.busy
                                    ? const SizedBox.square(
                                        key: ValueKey('manual-submit-busy'),
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.check_rounded,
                                        key: ValueKey('manual-submit-ready'),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey('production-quick-scanner-manual-hidden'),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickScannerStatus extends StatelessWidget {
  const _QuickScannerStatus({required this.text, required this.busy});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 250),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: AppMotion.fast,
                switchInCurve: AppMotion.standardDecelerate,
                switchOutCurve: AppMotion.standardAccelerate,
                child: busy
                    ? const SizedBox.square(
                        key: ValueKey('quick-scanner-status-busy'),
                        dimension: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.qr_code_scanner_rounded,
                        key: ValueKey('quick-scanner-status-ready'),
                        size: 17,
                        color: Colors.white,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  switchInCurve: AppMotion.standardDecelerate,
                  switchOutCurve: AppMotion.standardAccelerate,
                  child: Text(
                    text,
                    key: ValueKey(text),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickScannerUnavailableView extends StatelessWidget {
  const _QuickScannerUnavailableView();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            context.l10n.productionText('worker.scanner.unavailable'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
  }
}
