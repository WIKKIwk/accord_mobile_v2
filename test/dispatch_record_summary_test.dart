import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/dispatch_record_summary.dart';
import 'package:flutter/material.dart';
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
