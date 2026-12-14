import 'package:accord_mobile_v2/src/core/widgets/forms/inline_phone_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

void main() {
  const action = ValueKey('edit-phone');
  const input = ValueKey('phone-draft');

  testWidgets('a failed save or background refresh preserves the draft',
      (tester) async {
    var accepted = false;
    final submitted = <String>[];
    Widget editor(String phone, {bool saving = false}) => LocalizedTestApp(
          home: Scaffold(
              body: InlinePhoneField(
            phone: phone,
            saving: saving,
            inputKey: input,
            actionKey: action,
            onSave: (draft) async {
              submitted.add(draft);
              return accepted;
            },
          )),
        );
    await tester.pumpWidget(editor('   123   '));
    expect(find.text('123'), findsOneWidget);
    await tester.tap(find.byKey(action));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(input), '456');
    await tester.tap(find.byKey(action));
    await tester.pumpAndSettle();
    expect(submitted, ['456']);
    expect(find.byKey(input), findsOneWidget);
    await tester.pumpWidget(editor('789', saving: true));
    expect(tester.widget<IconButton>(find.byKey(action)).onPressed, isNull);
    expect(tester.widget<TextField>(find.byKey(input)).controller!.text, '456');
    await tester.pumpWidget(editor('789'));
    accepted = true;
    await tester.tap(find.byKey(action));
    await tester.pumpAndSettle();
    expect(submitted, ['456', '456']);
    expect(find.byKey(input), findsNothing);
    await tester.pumpWidget(editor('456'));
    expect(find.text('456'), findsOneWidget);
  });

  testWidgets('a compact field leaves ownership with the surrounding form',
      (tester) async {
    final controller = TextEditingController(text: '123');
    addTearDown(controller.dispose);
    await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
      body: InlinePhoneField.controlled(
        controller: controller,
        saving: false,
        compactAction: true,
        inputKey: input,
        actionKey: action,
        onSave: (_) async => true,
      ),
    )));
    expect(tester.getSize(find.byKey(action)), const Size.square(32));
    await tester.tap(find.byKey(action));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(input), '654');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(controller.text, '654');
    controller.text = '321';
    expect(controller.text, '321');
  });
}
