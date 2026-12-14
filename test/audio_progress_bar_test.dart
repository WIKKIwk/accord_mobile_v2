import 'package:accord_mobile_v2/src/core/widgets/display/audio_progress_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final bar = find.byType(AudioProgressBar);

  Widget player(
      {double value = 50,
      double width = 200,
      bool compact = false,
      ValueChanged<double>? onChanged,
      TextDirection direction = TextDirection.ltr}) {
    return MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Center(
          child: SizedBox(
            width: width,
            child: AudioProgressBar(
                value: value, max: 100, compact: compact, onChanged: onChanged),
          ),
        ),
      ),
    );
  }

  testWidgets('playhead follows the available width, direction and animation',
      (tester) async {
    final thumb =
        find.descendant(of: bar, matching: find.byType(AnimatedContainer));
    for (final width in [160.0, 350.0]) {
      await tester.pumpWidget(player(width: width));
      expect(tester.getCenter(thumb).dx, tester.getCenter(bar).dx);
    }
    await tester.pumpWidget(player(width: 350, value: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(thumb).dx, greaterThan(tester.getCenter(bar).dx));
    expect(tester.getTopRight(thumb).dx, lessThan(tester.getTopRight(bar).dx));
    await tester.pumpAndSettle();
    expect(tester.getTopRight(thumb).dx, tester.getTopRight(bar).dx);
    await tester.pumpWidget(
        player(value: 100, compact: true, direction: TextDirection.rtl));
    await tester.pumpAndSettle();
    expect(tester.getSize(bar).height, 24);
    expect(tester.getTopLeft(thumb).dx, tester.getTopLeft(bar).dx);
  });

  testWidgets('tap and drag report one bounded seek, cancel does not seek',
      (tester) async {
    final seeks = <double>[];
    await tester.pumpWidget(player(onChanged: seeks.add));
    await tester.tapAt(tester.getTopLeft(bar) + const Offset(60, 10));
    expect(seeks, [30]);
    final drag = await tester.startGesture(tester.getCenter(bar));
    await drag.moveBy(const Offset(40, 0));
    await drag.moveBy(const Offset(180, 0));
    await drag.up();
    expect(seeks, [30, 100]);
    final cancelled = await tester.startGesture(tester.getCenter(bar));
    await cancelled.moveBy(const Offset(-40, 0));
    await cancelled.cancel();
    expect(seeks, [30, 100]);
    await tester
        .pumpWidget(player(direction: TextDirection.rtl, onChanged: seeks.add));
    await tester.tapAt(tester.getTopLeft(bar) + const Offset(50, 10));
    expect(seeks.last, 75);
    await tester.pumpWidget(player(compact: true));
    await tester.tap(bar);
    expect(seeks.length, 3);
  });
}
