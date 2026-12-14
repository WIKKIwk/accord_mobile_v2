import 'package:accord_mobile_v2/src/core/widgets/feedback/spring_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'sheet handle centers and retains its own size in stretched layouts',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHandle(),
          AppSheetHandle(width: 42, height: 5, color: Colors.orange),
          Center(child: AppSheetHandle(width: 36, centered: false)),
          AppSheetHandle(width: 42, cornerRadius: 0),
        ],
      ),
    ));
    final bars = find.descendant(
      of: find.byType(AppSheetHandle),
      matching: find.byType(Container),
    );
    expect(tester.getSize(bars.at(0)), const Size(38, 4));
    expect(tester.getSize(bars.at(1)), const Size(42, 5));
    expect(tester.getSize(bars.at(2)), const Size(36, 4));
    expect(tester.getCenter(bars.first).dx, tester.getCenter(bars.last).dx);
    final box =
        tester.widget<Container>(bars.at(1)).decoration! as BoxDecoration;
    expect(box.color, Colors.orange);
    expect(box.borderRadius, BorderRadius.circular(99));
    final square =
        tester.widget<Container>(bars.last).decoration! as BoxDecoration;
    expect(tester.getSize(bars.last), const Size(42, 4));
    expect(square.borderRadius, BorderRadius.zero);
  });
}
