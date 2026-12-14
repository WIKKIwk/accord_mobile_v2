import 'package:accord_mobile_v2/src/core/widgets/lists/preference_option.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('palette options stay compact and tappable under a height limit',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200, maxWidth: 320),
            child: PreferenceOption(
              index: 0,
              itemCount: 2,
              title: 'Theme',
              swatches: const [Colors.blue, Colors.red],
              active: true,
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    ));
    final option = find.byType(PreferenceOption);
    expect(tester.getSize(option).height, lessThan(100));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('language choices show the supplied subtitle', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            PreferenceOption(
              index: 1,
              itemCount: 2,
              title: 'Inglizcha',
              subtitle: 'English',
              onTap: () {},
            ),
          ],
        ),
      ),
    ));
    expect(find.text('Inglizcha'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });
}
