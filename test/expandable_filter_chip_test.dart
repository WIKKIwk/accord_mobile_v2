import 'package:accord_mobile_v2/src/core/widgets/filters/expandable_filter_chip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('single selection and independent checkbox-style toggles',
      (tester) async {
    final values = {1};
    Future<void> show({required bool multi}) => tester.pumpWidget(LocalizedTestApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, refresh) => ExpandableFilterChip<int>(
                label: 'A',
                emptyLabel: 'All',
                icon: Icons.tune,
                selectedValue: multi ? null : 1,
                selectedValues: multi ? values : null,
                expanded: true,
                onToggle: () {},
                onSelect: (v) => refresh(() {
                  if (!values.add(v)) values.remove(v);
                }),
                options: const [
                  FilterChipOption(value: 1, label: 'First'),
                  FilterChipOption(value: 2, label: 'Second'),
                ],
              ),
            ),
          ),
        ));

    await show(multi: false);
    expect(find.text('A: First'), findsOneWidget);
    await show(multi: true);
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(find.text('A: 2'), findsOneWidget);
    expect(
        tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .every((chip) => chip.selected),
        isTrue);
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(find.text('A: Second'), findsOneWidget);
    await tester.tap(find.text('Second'));
    await tester.pumpAndSettle();
    expect(find.text('A: All'), findsOneWidget);
  });
}
