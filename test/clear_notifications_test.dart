import 'package:accord_mobile_v2/src/core/notifications/store/notification_hidden_store.dart';
import 'package:accord_mobile_v2/src/core/notifications/store/notification_unread_store.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/clear_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/localized_test_app.dart';

void main() {
  SessionProfile account(String ref) => SessionProfile(
        role: UserRole.customer,
        ref: ref,
        displayName: '',
        legalName: '',
        avatarUrl: '',
        phone: '',
        capabilities: const ['customer.access'],
      );
  final hidden = NotificationHiddenStore.instance;
  final unread = NotificationUnreadStore.instance;
  final original = account('first');
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.profile = original;
    await unread.markUnread(profile: original, ids: ['a', 'b']);
  });
  tearDown(() async {
    await hidden.clearAll();
    await unread.clearAll();
    AppSession.instance.profile = null;
  });

  for (final action in ['cancel', 'account change', 'sign out', 'confirm']) {
    testWidgets('clear history handles $action', (tester) async {
      final ids = ['a'];
      bool? result;
      var reads = 0;
      await tester.pumpWidget(LocalizedTestApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () async {
                        result = await confirmAndClearNotifications(context,
                            currentIds: () {
                          reads++;
                          return ids;
                        });
                      },
                      child: const Text('Clear'),
                    ))),
      ));
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      ids.add('b');
      if (action == 'account change') {
        AppSession.instance.profile = account('next');
      } else if (action == 'sign out') {
        AppSession.instance.profile = null;
      }
      await tester.tap(action == 'cancel'
          ? find.byType(OutlinedButton)
          : find.byType(FilledButton));
      await tester.pumpAndSettle();
      final accepted = action == 'confirm';
      expect(result, accepted);
      expect(reads, accepted ? 1 : 0);
      expect(hidden.hiddenIdsForProfile(original),
          accepted ? {'a', 'b'} : <String>{});
      expect(hidden.hiddenIdsForProfile(account('next')), isEmpty);
      expect(unread.hasUnreadForProfile(original), !accepted);
    });
  }
}
