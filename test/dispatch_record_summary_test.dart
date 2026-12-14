import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/dispatch_record_list.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/dispatch_record_summary.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/pending_dispatch_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

const _record = DispatchRecord(
  id: 'D1',
  supplierRef: '',
  supplierName: 'Supplier',
  itemCode: 'C',
  itemName: 'Item',
  uom: 'kg',
  sentQty: 20,
  acceptedQty: 12,
  amount: 0,
  currency: '',
  note: 'Deliver today',
  eventType: '',
  highlight: '',
  status: DispatchStatus.partial,
  createdLabel: '10:45',
);

void main() {
  testWidgets('pending row uses the code or the supplier selected by its host',
      (tester) async {
    for (final subtitle in [_record.itemCode, _record.supplierName]) {
      await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
          body: PendingDispatchRow(record: _record, subtitle: subtitle),
        ),
      ));
      expect(find.text(subtitle), findsOneWidget);
      expect(find.text('20 kg'), findsOneWidget);
      expect(find.text('10:45'), findsOneWidget);
    }
  });

  testWidgets(
      'dispatch list keeps the empty message and opens the selected record',
      (tester) async {
    DispatchRecord? selected;
    Widget list(List<DispatchRecord> items) => LocalizedTestApp(
          home: Scaffold(
            body: DispatchRecordList(
              items: items,
              onOpen: (record) => selected = record,
              showAcceptedQuantity: false,
              emptyText: 'No records',
              onRefresh: () async {},
            ),
          ),
        );
    await tester.pumpWidget(list([]));
    expect(find.text('No records'), findsOneWidget);
    await tester.pumpWidget(list([_record]));
    await tester.tap(find.text('20 kg'));
    expect(selected, same(_record));
  });

  testWidgets(
      'dispatch summary preserves the category and detail quantity rules',
      (tester) async {
    for (final showAccepted in [true, false]) {
      await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
            body: DispatchRecordSummary(
          record: _record,
          showAcceptedQuantity: showAccepted,
        )),
      ));
      final l10n = tester.element(find.byType(DispatchRecordSummary)).l10n;
      expect(find.text('20 kg'), findsOneWidget);
      expect(find.text('10:45'), findsOneWidget);
      expect(find.text('Deliver today'), findsOneWidget);
      expect(find.text(l10n.acceptedQtyLabel(12, 'kg')),
          showAccepted ? findsOneWidget : findsNothing);
    }
  });
}
