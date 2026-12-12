import 'dart:convert';

import 'package:accord_mobile_v2/src/core/notifications/store/notification_hidden_store.dart';
import 'package:accord_mobile_v2/src/core/notifications/store/notification_history.dart';
import 'package:accord_mobile_v2/src/core/notifications/store/notification_unread_store.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final hidden = NotificationHiddenStore.instance;
  final unread = NotificationUnreadStore.instance;
  SessionProfile profile(UserRole role, String ref) => SessionProfile(
        role: role,
        ref: ref,
        displayName: '',
        legalName: '',
        phone: '',
        avatarUrl: '',
        capabilities: ['${role.name}.access'],
      );
  final customer = profile(UserRole.customer, 'X');
  final supplier = profile(UserRole.supplier, 'X');

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'notification_hidden_v1': '{"customer:X":["a"]}',
      'notification_unread_v1':
          '{"customer:X":["a","b","c"],"supplier:X":["a"]}',
    });
    await hidden.load();
    await unread.load();
  });

  tearDown(() async {
    AppSession.instance.profile = null;
    await hidden.clearAll();
    await unread.clearAll();
  });

  test('restores separate v1 maps and reconciles only the active role',
      () async {
    expect(hidden.hiddenIdsForProfile(customer), {'a'});
    expect(unread.unreadIdsForProfile(customer), {'a', 'b', 'c'});
    expect(await syncNotificationHistory(profile: customer, ids: ['a', 'b']),
        {'b'});
    await hideNotifications(profile: customer, ids: [' b ', 'b']);
    expect(unread.hasUnreadForProfile(customer), isFalse);
    expect(unread.unreadIdsForProfile(supplier), {'a'});
    expect(hidden.hiddenIdsForProfile(supplier), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('notification_hidden_v1')!), {
      'customer:X': ['a', 'b']
    });
    expect(jsonDecode(prefs.getString('notification_unread_v1')!), {
      'supplier:X': ['a']
    });
  });

  test('duplicate ids are silent and consuming a snapshot only removes matches',
      () async {
    var notifications = 0;
    void changed() {
      notifications++;
    }

    unread.addListener(changed);
    try {
      await unread.markUnread(profile: customer, ids: [' x ', 'y', 'x', '']);
      await unread.markUnread(profile: customer, ids: ['x']);
      unread.unreadIdsForProfile(customer).clear();
      expect(notifications, 1);
      expect(await unread.consumeUnread(profile: customer, ids: ['x', 'z']),
          {'x'});
      expect(unread.unreadIdsForProfile(customer), {'y'});
      expect(notifications, 2);
    } finally {
      unread.removeListener(changed);
    }
  });

  test('a missing session is a no-op and another profile stays isolated',
      () async {
    AppSession.instance.profile = null;
    await unread.markUnread(profile: null, ids: ['a']);
    expect(unread.hasUnreadForProfile(null), isFalse);
    AppSession.instance.profile = customer;
    await unread.markUnread(profile: null, ids: ['a']);
    expect(
        unread.unreadIdsForProfile(profile(UserRole.customer, 'Y')), isEmpty);
    expect(unread.unreadIdsForProfile(customer), {'a'});
  });
}
