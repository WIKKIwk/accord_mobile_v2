import 'package:accord_mobile_v2/src/core/widgets/display/app_status_chip.dart';
import 'package:accord_mobile_v2/src/features/shared/models/wip_batch_status.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/wip_status_chip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  test('WIP values round-trip through the API with case and whitespace changes',
      () {
    for (final state in WipBatchStatus.values) {
      expect(WipBatchStatus.fromApiValue(' ${state.apiValue.toUpperCase()} '),
          state);
    }
    expect(WipBatchStatus.fromApiValue(''), isNull);
    expect(WipBatchStatus.fromApiValue('other'), isNull);
  });

  testWidgets(
      'WIP states keep their labels and colors, including an unknown value',
      (tester) async {
    final theme = ThemeData.light();
    final colors = theme.colorScheme;
    for (final (value, label, color) in [
      ('waiting', 'Kutmoqda', colors.tertiaryContainer),
      ('in_use', 'Ishda', colors.primaryContainer),
      ('processed', 'Tugadi', colors.secondaryContainer),
      ('other', 'Belgilanmagan', colors.surfaceContainerHighest),
    ]) {
      await tester.pumpWidget(LocalizedTestApp(
        theme: theme,
        home: Scaffold(
          body: WipStatusChip(status: WipBatchStatus.fromApiValue(value)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      expect(
          tester.widget<AppStatusChip>(find.byType(AppStatusChip)).background,
          color);
    }
  });

  testWidgets('compact WIP chip respects the label supplied by the page',
      (tester) async {
    await tester.pumpWidget(const LocalizedTestApp(
      home: Scaffold(
        body: WipStatusChip(
          status: WipBatchStatus.waiting,
          label: 'Next step',
          compact: true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final label = tester.widget<Text>(find.text('Next step'));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);
    expect(find.text('Kutmoqda'), findsNothing);
  });
}
