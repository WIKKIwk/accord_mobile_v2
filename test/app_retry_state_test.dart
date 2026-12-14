import 'package:accord_mobile_v2/src/core/widgets/shell/app_retry_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  testWidgets(
      'a tall error remains readable and retry works in a short viewport',
      (tester) async {
    var attempts = 0;
    await tester.pumpWidget(LocalizedTestApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 124,
          child: AppRetryState(
            message:
                'Server bilan aloqa uzildi. Ulanishni tekshirib, qayta urinib ko‘ring.',
            onRetry: () async {
              attempts++;
            },
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final retry = find.byType(TextButton);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry.hitTestable());
    await tester.pumpAndSettle();
    expect(attempts, 1);
  });

  test('content width scales from phone width', () {
    expect(
      AppRetryState.contentWidthFor(const Size(390, 844)),
      closeTo(343.2, 0.1),
    );
  });

  test('content width clamps on narrow screens', () {
    expect(AppRetryState.contentWidthFor(const Size(300, 600)), 280.0);
  });
}
