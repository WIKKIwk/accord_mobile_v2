import 'package:accord_mobile_v2/src/core/widgets/feedback/list_error_card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets('list error card displays an exception as a localized message',
      (tester) async {
    await tester.pumpWidget(LocalizedTestApp(
      home: ListErrorCard(error: Exception('Offline')),
    ));
    expect(find.text('Exception: Offline'), findsOneWidget);
  });
}
