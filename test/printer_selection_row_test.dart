import 'package:accord_mobile_v2/src/core/widgets/printing/printer_selection_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('local, busy and selectable printers keep distinct behavior',
      (tester) async {
    final choices = <String>[];
    Future<void> show({required bool wifi, bool busy = false}) async {
      await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
          body: PrinterSelectionRow(
            label: 'Line 1',
            showWifiSelector: wifi,
            wifiPrinter: 'godex',
            onWifiChanged: busy ? null : choices.add,
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    final menu = find.byType(DropdownButton<String>);
    await show(wifi: false);
    expect(menu, findsNothing);
    await show(wifi: true, busy: true);
    expect(tester.widget<DropdownButton<String>>(menu).onChanged, isNull);
    expect(choices, isEmpty);
    await show(wifi: true);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zebra').last);
    await tester.pumpAndSettle();
    expect(choices, ['zebra']);
  });
}
