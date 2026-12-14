import 'package:accord_mobile_v2/src/features/catalog/presentation/widgets/item_group_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('the group field stays inactive without options or permission',
      (tester) async {
    for (final enabled in [false, true]) {
      await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
          body: ItemGroupPickerField(
            label: 'Category',
            placeholder: 'Pick',
            hintText: 'Search',
            value: null,
            groups: enabled ? const [] : const ['A'],
            enabled: enabled,
            onChanged: (_) => fail('inactive picker must not change the value'),
          ),
        ),
      ));
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    }
  });
  testWidgets('cancel keeps the original group and choosing returns one result',
      (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(LocalizedTestApp(
      home: Scaffold(
        body: ItemGroupPickerField(
          label: 'Category',
          sheetTitle: 'Pick parent',
          placeholder: 'Pick',
          hintText: 'Search',
          value: 'Original',
          groups: const ['Original', 'Chosen', 'Other'],
          enabled: true,
          onChanged: changes.add,
        ),
      ),
    ));
    for (final cancel in [true, false]) {
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      expect(find.text('Pick parent'), findsOneWidget);
      if (cancel) {
        Navigator.of(tester.element(find.text('Pick parent'))).pop();
      } else {
        expect(find.text('Other'), findsOneWidget);
        await tester.enterText(find.byType(SearchBar), ' cHoS ');
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.text('Other'), findsNothing);
        await tester.tap(find.text('Chosen'));
      }
      await tester.pumpAndSettle();
      expect(changes, cancel ? isEmpty : equals(['Chosen']));
    }
  });
}
