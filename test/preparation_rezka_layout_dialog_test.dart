import 'package:accord_mobile_v2/src/features/preparation/presentation/preparation_rezka_layout_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('master confirms the physical order of individual lanes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    List<String>? confirmed;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            confirmed = await pickPreparationRezkaLaneOrder(context, const [
              (orderId: 'A', label: 'Order A', width: 600),
              (orderId: 'C', label: 'Order C', width: 400),
              (orderId: 'B', label: 'Order B', width: 700),
              (orderId: 'D', label: 'Order D', width: 800),
            ]);
          },
          child: const Text('Open'),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final list = tester.widget<ReorderableListView>(
      find.byType(ReorderableListView),
    );
    list.onReorderItem!(2, 1);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Order B')).dy,
        lessThan(tester.getTopLeft(find.text('Order C')).dy));
    await tester.tap(find.text('Tartibni tasdiqlash'));
    await tester.pumpAndSettle();
    expect(confirmed, ['A', 'B', 'C', 'D']);
  });
}
