import 'dart:math' as math;

import 'package:accord_mobile_v2/src/core/widgets/scroll/bottom_stretch_scroll_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('only bottom drags stretch, and releasing resets the section',
      (tester) async {
    const key = ValueKey('content');
    final observed = <ScrollMetrics>[];
    final bubbled = <ScrollNotification>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            bubbled.add(notification);
            return false;
          },
          child: BottomStretchScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(8),
            onScroll: observed.add,
            child: const SizedBox(key: key, height: 100),
          ),
        ),
      ),
    );
    final element = tester.element(find.byKey(key));
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.padding, const EdgeInsets.all(8));
    expect(list.physics, isA<AlwaysScrollableScrollPhysics>());
    final bottom = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 200,
      pixels: 200,
      viewportDimension: 600,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );
    double scaleY() => tester
        .widget<Transform>(
          find
              .ancestor(of: find.byKey(key), matching: find.byType(Transform))
              .first,
        )
        .transform
        .entry(1, 1);
    Future<void> pull(double distance,
        {bool drag = true, bool atBottom = true}) async {
      OverscrollNotification(
        metrics: atBottom ? bottom : bottom.copyWith(pixels: 80),
        context: element,
        overscroll: distance,
        dragDetails:
            drag ? DragUpdateDetails(globalPosition: Offset.zero) : null,
      ).dispatch(element);
      await tester.pumpAndSettle();
    }

    await pull(50, drag: false);
    await pull(50, atBottom: false);
    await pull(-50);
    expect(scaleY(), 1.0);
    await pull(110);
    expect(scaleY(), closeTo(1 + (1 - math.exp(-1)) * .075, 1e-7));
    await pull(400);
    expect(scaleY(), closeTo(1 + (1 - math.exp(-280 / 110)) * .075, 1e-7));
    ScrollEndNotification(metrics: bottom, context: element).dispatch(element);
    await tester.pumpAndSettle();
    expect(scaleY(), 1.0);
    expect(observed, hasLength(6));
    expect(bubbled.map((n) => n.metrics), orderedEquals(observed));
  });
}
