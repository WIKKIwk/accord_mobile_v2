import 'package:accord_mobile_v2/src/core/widgets/lists/refreshable_retry_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('both retry and pull-to-refresh work on a short list',
      (tester) async {
    var calls = 0;
    const padding = EdgeInsets.only(top: 4, bottom: 112);
    await tester.pumpWidget(LocalizedTestApp(
      home: Scaffold(
        body: RefreshableRetryList(
          padding: padding,
          onRetry: () async {
            calls++;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<ListView>(find.byType(ListView)).padding, padding);
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.drag(find.byType(ListView), const Offset(0, 240));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });
}
