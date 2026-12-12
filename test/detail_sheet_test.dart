import 'package:accord_mobile_v2/src/core/widgets/feedback/app_sheet_handle.dart';
import 'package:accord_mobile_v2/src/core/widgets/feedback/detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('detail sheet scrolls long contents clear of the bottom inset',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(viewPadding: EdgeInsets.only(bottom: 34)),
        child: DetailSheet(
          children: [
            Text('Title'),
            SizedBox(height: 1000),
            Text('Last'),
          ],
        ),
      ),
    ));
    expect(find.byType(AppSheetHandle), findsOneWidget);
    final viewport = find.byType(SingleChildScrollView);
    expect(tester.getTopLeft(find.text('Title')), const Offset(20, 32));
    await tester.drag(viewport, const Offset(0, -1000));
    await tester.pumpAndSettle();
    final bottom = tester.getBottomRight(viewport).dy;
    expect(
        tester.getBottomRight(find.text('Last')).dy, closeTo(bottom - 54, 0.1));
    expect(tester.takeException(), isNull);
  });
}
