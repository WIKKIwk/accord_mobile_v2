import 'package:accord_mobile_v2/src/core/widgets/feedback/dialog_title_row.dart';
import 'package:accord_mobile_v2/src/features/directory/presentation/widgets/warehouse_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('warehouse selection survives filtering until confirmation',
      (tester) async {
    String? selection;
    await tester.pumpWidget(LocalizedTestApp(
      home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          onPressed: () async {
            selection = await showWarehousePicker(
              context,
              available: ['First', 'Second'],
            );
          },
          child: const Text('Pick'),
        );
      })),
    ));
    Future<void> open() async {
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
    }

    await open();
    final search =
        find.byKey(const ValueKey('admin-material-warehouses-search'));
    final confirm =
        find.byKey(const ValueKey('admin-material-warehouse-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(search, ' SECOND ');
    await tester.pumpAndSettle();
    expect(find.text('First'), findsNothing);
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    await tester.enterText(search, 'no matches');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(selection, 'Second');

    await open();
    expect(find.text('First'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(selection, isNull);
  });

  testWidgets('a disabled close action keeps its tooltip', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Material(
        child: DialogTitleRow(
          title: 'Saving',
          onClose: null,
          closeTooltip: 'Close',
        ),
      ),
    ));
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed, isNull);
  });
}
