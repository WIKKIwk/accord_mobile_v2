import 'dart:async';

import 'package:accord_mobile_v2/src/core/widgets/scroll/top_refresh_scroll_physics.dart';
import 'package:accord_mobile_v2/src/core/widgets/shell/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/localized_test_app.dart';

void main() {
  const physics = TopRefreshScrollPhysics();

  TestWidgetsFlutterBinding.ensureInitialized();

  test('allows springy top and bottom overscroll on short content', () {
    final metrics = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 0,
      pixels: 0,
      viewportDimension: 600,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );

    expect(physics.shouldAcceptUserOffset(metrics), isTrue);
    expect(physics.applyBoundaryConditions(metrics, -40), 0.0);
    expect(physics.applyBoundaryConditions(metrics, 40), 0.0);
  });

  test('springs back with ballistic simulation when pulled out of range', () {
    final overscrolledTop = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 0,
      pixels: -48,
      viewportDimension: 600,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );
    final overscrolledBottom = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 200,
      pixels: 248,
      viewportDimension: 600,
      axisDirection: AxisDirection.down,
      devicePixelRatio: 1,
    );

    expect(
      physics.createBallisticSimulation(overscrolledTop, 0),
      isA<BouncingScrollSimulation>(),
    );
    expect(
      physics.createBallisticSimulation(overscrolledBottom, 0),
      isA<BouncingScrollSimulation>(),
    );
  });

  testWidgets(
      'AppRefreshIndicator triggers on bouncing pull without double-translating during drag',
      (tester) async {
    var refreshCalls = 0;
    final completer = Completer<void>();
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      LocalizedTestApp(
        home: Scaffold(
          body: AppRefreshIndicator(
            allowRefreshOnShortContent: true,
            onRefresh: () {
              refreshCalls++;
              return completer.future;
            },
            child: ListView(
              controller: controller,
              physics: const TopRefreshScrollPhysics(),
              children: const [
                SizedBox(height: 80, child: Text('Birinchi qator')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(const Offset(200, 120));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 140));
    await tester.pump();

    // The list itself overscrolled negatively; AnimatedContainer must not add
    // extra translation on top of bouncing overscroll while dragging.
    expect(controller.offset, lessThan(-56.0));
    final containerDuringDrag = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppRefreshIndicator),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(containerDuringDrag.transform!.getTranslation().y, 0.0);

    await gesture.up();
    await tester.pump();
    expect(refreshCalls, 1);

    // Mid-bounce while refresh is in flight: AnimatedContainer compensates the
    // shrinking negative scroll offset so the list stays smoothly pinned near
    // refresh headroom (68.0) without jumping.
    await tester.pump(const Duration(milliseconds: 120));
    final containerMidBounce = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppRefreshIndicator),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final visualOffsetMidBounce =
        containerMidBounce.transform!.getTranslation().y - controller.offset;
    expect(visualOffsetMidBounce, closeTo(68.0, 1.5));

    // Once the bouncing simulation finishes while refresh is still in flight,
    // scroll offset is back at 0 and AnimatedContainer holds the full 68.0.
    await tester.pump(const Duration(milliseconds: 1000));
    final containerWhileRefreshing = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppRefreshIndicator),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(controller.offset, closeTo(0.0, 0.5));
    expect(containerWhileRefreshing.transform!.getTranslation().y, 68.0);

    completer.complete();
    await tester.pumpAndSettle();
    final containerAfterRefresh = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppRefreshIndicator),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(containerAfterRefresh.transform!.getTranslation().y, 0.0);
  });

  testWidgets('short pull before threshold springs back without refreshing',
      (tester) async {
    var refreshCalls = 0;
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      LocalizedTestApp(
        home: Scaffold(
          body: AppRefreshIndicator(
            allowRefreshOnShortContent: true,
            onRefresh: () async => refreshCalls++,
            child: ListView(
              controller: controller,
              physics: const TopRefreshScrollPhysics(),
              children: const [
                SizedBox(height: 80, child: Text('Qisqa ro‘yxat')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 70));
    await tester.pumpAndSettle();

    expect(refreshCalls, 0);
    expect(controller.offset, closeTo(0.0, 0.5));
  });
}
