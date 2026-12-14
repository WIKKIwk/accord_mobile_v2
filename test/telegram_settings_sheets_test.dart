import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/features/admin/telegram/models/telegram_models.dart';
import 'package:accord_mobile_v2/src/features/admin/telegram/presentation/telegram_bot_settings_sheet.dart';
import 'package:accord_mobile_v2/src/features/admin/telegram/presentation/telegram_userbot_settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/localized_test_app.dart';

Future<void> _open<T>(
    WidgetTester tester, Widget sheet, ValueChanged<T?> onResult) async {
  await tester.pumpWidget(LocalizedTestApp(
    home: Scaffold(
      body: Builder(
          builder: (context) => TextButton(
                onPressed: () async => onResult(await showModalBottomSheet<T>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => sheet,
                )),
                child: const Text('Open'),
              )),
    ),
  ));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  final secret = tester.widget<TextField>(find.byType(TextField).last);
  expect(secret.obscureText, isTrue);
  expect(secret.controller!.text, isEmpty);
}

void main() {
  testWidgets('bot form keeps the token hint and ignores an empty username',
      (tester) async {
    TelegramBotSettingsInput? result;
    await _open<TelegramBotSettingsInput>(
      tester,
      const TelegramBotSettingsSheet(
        initial: TelegramBotSettings(
            botUsername: '', tokenConfigured: true, tokenHint: 'saved'),
      ),
      (value) => result = value,
    );
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.last).decoration!.hintText, 'saved');
    await tester.tap(find.byIcon(Icons.save_rounded));
    await tester.pumpAndSettle();
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.first, '  app_bot  ');
    await tester.enterText(fields.last, '  test-value  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result?.botUsername, 'app_bot');
    expect(result?.botToken, 'test-value');
  });

  for (final configured in [false, true]) {
    testWidgets(
        'userbot validates a new hash and retains an existing one, configured=$configured',
        (tester) async {
      TelegramUserbotSettingsInput? result;
      await _open<TelegramUserbotSettingsInput>(
        tester,
        TelegramUserbotSettingsSheet(
          initial: TelegramUserbotSettings(
              apiId: null, apiHashConfigured: configured),
        ),
        (value) => result = value,
      );
      final fields = find.byType(TextField);
      final l10n = tester.element(fields.first).l10n;
      final save = find.byIcon(Icons.save_rounded);
      expect(tester.widget<TextField>(fields.first).keyboardType,
          TextInputType.number);
      expect(tester.widget<TextField>(fields.last).enableSuggestions, isFalse);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text(l10n.adminTelegramUserbotApiIdInvalid), findsOneWidget);
      await tester.enterText(fields.first, '27');
      const hash = '0123456789abcdef0123456789abcdef';
      if (!configured) {
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(l10n.adminTelegramUserbotApiHashRequired),
            findsOneWidget);
        await tester.enterText(fields.last, 'short');
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
            find.text(l10n.adminTelegramUserbotApiHashInvalid), findsOneWidget);
        await tester.enterText(fields.last, hash);
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(result?.apiId, 27);
      expect(result?.apiHash, configured ? '' : hash);
    });
  }
}
