import 'package:accord_mobile_v2/src/core/widgets/forms/clearable_picker_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selection, clear and loading respect the form state',
      (tester) async {
    int picks = 0;
    int clears = 0;
    Future<void> show(
        {bool selected = false,
        bool enabled = true,
        bool loading = false}) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ClearablePickerField(
            label: 'Item',
            text: selected ? 'Chosen' : 'Pick item',
            style: const ButtonStyle(),
            onPick: () => picks++,
            onClear: selected ? () => clears++ : null,
            clearTooltip: 'Clear item',
            enabled: enabled,
            loading: loading,
          ),
        ),
      ));
    }

    await show();
    expect(find.byTooltip('Clear item'), findsNothing);
    await tester.tap(find.text('Pick item'));
    expect(picks, 1);
    await show(selected: true, enabled: false, loading: true);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed, isNull);
    await show(selected: true);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    await tester.tap(find.byTooltip('Clear item'));
    expect(clears, 1);
    expect(picks, 1);
  });
}
