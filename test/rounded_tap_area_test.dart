import 'package:accord_mobile_v2/src/core/widgets/buttons/rounded_tap_area.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rounded tap area hits empty space and honors disabled state',
      (tester) async {
    var taps = 0;
    Widget build(VoidCallback? onTap) => Center(
          child: RoundedTapArea(
            borderRadius: 18,
            onTap: onTap,
            child: const SizedBox(width: 100, height: 44),
          ),
        );
    await tester.pumpWidget(build(() => taps++));
    final area = find.byType(RoundedTapArea);
    expect(tester.widget<ClipRRect>(find.byType(ClipRRect)).borderRadius,
        BorderRadius.circular(18));
    await tester.tap(area);
    expect(taps, 1);
    await tester.pumpWidget(build(null));
    await tester.tap(area);
    expect(taps, 1);
  });
}
