import 'package:accord_mobile_v2/src/core/widgets/navigation/fab_action_menu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder toggleButton() => find.ancestor(
        of: find.byIcon(Icons.add),
        matching: find.byType(InkWell),
      );

  testWidgets('an inline menu follows its owner and survives a quick reversal',
      (tester) async {
    final open = ValueNotifier(false);
    addTearDown(open.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: open,
              builder: (context, value, child) => FabActionMenu(
                open: value,
                closedLabel: 'Open menu',
                openLabel: 'Close menu',
                closedIcon: Icons.add,
                onToggle: () => open.value = !open.value,
                actions: [
                  FabMenuAction(
                    title: 'Add item',
                    icon: Icons.edit,
                    onTap: () => taps++,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(toggleButton());
    await tester.pump();
    expect(open.value, isTrue);
    await tester.pump(const Duration(milliseconds: 90));
    open.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    open.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(open.value, isTrue);
    await tester.tap(toggleButton());
    await tester.pump();
    expect(open.value, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('overlay dismisses independently and dispatches one action',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FabOverlayActionMenu(
              closedIcon: Icons.add,
              closedLabel: 'Open menu',
              openLabel: 'Close menu',
              columns: 2,
              actions: [
                FabMenuAction(
                  title: 'Pick',
                  icon: Icons.edit,
                  onTap: () => taps++,
                ),
                FabMenuAction(
                  title: 'Other',
                  icon: Icons.search,
                  onTap: () => taps += 10,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(toggleButton());
    await tester.pumpAndSettle();
    expect(find.text('Pick'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Pick'), findsNothing);
    expect(taps, 0);
    await tester.tap(toggleButton());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    expect(find.text('Pick'), findsNothing);
    expect(taps, 1);
    expect(dockActionMenuOpen.value, isFalse);
    expect(tester.takeException(), isNull);
  });
}
