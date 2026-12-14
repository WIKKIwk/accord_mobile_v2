import 'dart:async';

import 'package:accord_mobile_v2/src/app/app_router.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/supplier/presentation/supplier_confirm_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('supplier confirm ignores repeated taps while submitting', (
    tester,
  ) async {
    final completer = Completer<DispatchRecord>();
    var submitCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routes: {
          AppRoutes.supplierSuccess: (_) =>
              const Scaffold(body: SizedBox.shrink()),
        },
        home: SupplierConfirmScreen(
          args: const SupplierConfirmArgs(
            item: SupplierItem(
              code: 'ITEM-001',
              name: 'Rice',
              uom: 'Kg',
              warehouse: 'Stores - A',
            ),
            qty: 12,
          ),
          submitDispatch: (_) {
            submitCalls += 1;
            return completer.future;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final submitButton = find.widgetWithText(FilledButton, 'Ha, jo‘natishni saqlash');
    expect(submitButton, findsOneWidget);

    final tapPosition = tester.getCenter(submitButton);
    await tester.tap(submitButton);
    await tester.pump();

    expect(submitCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    final busyButton = find.byType(FilledButton);
    expect(tester.widget<FilledButton>(busyButton).onPressed, isNull);
    expect(tester.getRect(busyButton).contains(tapPosition), isTrue);
    // The busy button is behind an AbsorbPointer. Repeat the physical tap.
    await tester.tapAt(tapPosition);
    await tester.pump();

    expect(submitCalls, 1);

    completer.complete(
      const DispatchRecord(
        id: 'MAT-PRE-0001',
        supplierRef: 'SUP-001',
        supplierName: 'Supplier',
        itemCode: 'ITEM-001',
        itemName: 'Rice',
        uom: 'Kg',
        sentQty: 12,
        acceptedQty: 0,
        amount: 0,
        currency: '',
        note: '',
        eventType: '',
        highlight: '',
        status: DispatchStatus.pending,
        createdLabel: '2026-03-23T08:40:41Z',
      ),
    );
    await tester.pumpAndSettle();

    expect(submitCalls, 1);
  });
}
