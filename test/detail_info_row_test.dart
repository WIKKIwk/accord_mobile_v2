import 'package:accord_mobile_v2/src/core/widgets/display/detail_info_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'compact, plain and emphasized details keep distinct values and spacing',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            DetailInfoRow(label: 'Batch', value: '  22  '),
            DetailInfoRow.plain(label: 'Code', value: '    '),
            DetailInfoRow.plain(label: 'Weight', value: '  600  '),
            DetailInfoRow.emphasized(label: 'Order', value: 'A'),
            DetailInfoRow(
                label: 'Stage', value: 'B', icon: Icons.info, labelWidth: 96),
          ],
        ),
      ),
    ));
    expect(tester.getTopLeft(find.text('  22  ')).dx, 104);
    expect(tester.getTopLeft(find.text('-')).dx, 72);
    expect(find.text('600'), findsOneWidget);
    expect(tester.getTopLeft(find.text('A')).dx, 82);
    expect(
        tester.widget<Text>(find.text('A')).style!.fontWeight, FontWeight.w700);
    expect(tester.getTopLeft(find.text('B')).dx, 17 + 8 + 96);
  });
}
