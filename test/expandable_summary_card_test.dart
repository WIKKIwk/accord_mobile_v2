import 'package:accord_mobile_v2/src/core/widgets/lists/expandable_section_header.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/expandable_summary_card.dart';
import 'package:accord_mobile_v2/src/core/widgets/lists/m3_segmented_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final compact in [false, true]) {
    testWidgets('only the header toggles details, compact=$compact',
        (tester) async {
      final changes = <bool>[];
      var detailBuilds = 0;
      var actions = 0;
      var expanded = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ExpandableSummaryCard(
              slot: M3SegmentVerticalSlot.top,
              icon: Icons.info_outline,
              title: 'Summary',
              subtitle: 'Status',
              compact: compact,
              expanded: expanded,
              onExpandedChanged: (value) {
                changes.add(value);
                setState(() => expanded = value);
              },
              detailsBuilder: (_) {
                detailBuilds++;
                return TextButton(
                  onPressed: () => actions++,
                  child: const Text('Update'),
                );
              },
            ),
          ),
        ),
      ));
      expect(detailBuilds, 0);
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(actions, 1);
      expect(changes, [true]);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      expect(find.text('Update'), findsNothing);
    });
  }

  testWidgets('a disabled section header does not accept a tap',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ExpandableSectionHeader(
          title: 'Pending',
          expanded: false,
          onTap: null,
        ),
      ),
    ));
    expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
  });
}
