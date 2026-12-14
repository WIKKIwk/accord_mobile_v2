import 'package:accord_mobile_v2/src/core/widgets/scanner/scan_status_pill.dart';
import 'package:accord_mobile_v2/src/core/widgets/scanner/scanner_torch_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class _TorchController extends ValueNotifier<MobileScannerState>
    implements MobileScannerController {
  _TorchController() : super(const MobileScannerState.uninitialized());

  @override
  Future<void> toggleTorch() async {
    value = value.copyWith(
      torchState:
          value.torchState == TorchState.on ? TorchState.off : TorchState.on,
    );
  }

  @override
  Future<void> dispose() async => super.dispose();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('both torch controls follow availability and one controller',
      (tester) async {
    final controller = _TorchController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Row(children: [
      ScannerTorchButton(
          controller: controller, turnOnLabel: 'On', turnOffLabel: 'Off'),
      ScannerTorchButton.tonal(controller: controller),
    ]))));
    expect(find.byIcon(Icons.flash_off_rounded), findsNothing);
    controller.value = controller.value.copyWith(
      isInitialized: true,
      isRunning: true,
      torchState: TorchState.off,
    );
    await tester.pump();
    expect(find.byIcon(Icons.flash_off_rounded), findsNWidgets(2));
    expect(find.byTooltip('On'), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(find.byTooltip('Off'), findsOneWidget);
    expect(find.byIcon(Icons.flash_on_rounded), findsNWidgets(2));
    controller.value =
        controller.value.copyWith(torchState: TorchState.unavailable);
    await tester.pump();
    expect(find.byIcon(Icons.flash_on_rounded), findsNothing);
  });

  testWidgets('feedback and overlay have separate status appearances',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: Column(children: [
      ScanStatusPill(text: 'Scan', isBusy: false),
      ScanStatusPill.feedback(text: 'Retry', isBusy: false, isError: true),
      ScanStatusPill.feedback(text: 'Loading', isBusy: true, isError: false),
    ]))));
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final retry = find.text('Retry');
    final card = tester
        .widget<Card>(find.ancestor(of: retry, matching: find.byType(Card)));
    expect(
        card.color, Theme.of(tester.element(retry)).colorScheme.errorContainer);
  });
}
