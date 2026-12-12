import '../../../features/shared/models/app_models.dart';
import 'notification_hidden_store.dart';
import 'notification_unread_store.dart';

Future<void> hideNotifications({
  required SessionProfile? profile,
  required Iterable<String> ids,
}) async {
  final currentIds = ids.toSet();
  await NotificationHiddenStore.instance
      .hideAll(profile: profile, ids: currentIds);
  await NotificationUnreadStore.instance
      .markSeen(profile: profile, ids: currentIds);
}

/// Keep unread state only for visible records in the latest history.
Future<Set<String>> syncNotificationHistory({
  required SessionProfile? profile,
  required Iterable<String> ids,
}) async {
  final unread = NotificationUnreadStore.instance;
  final hidden = NotificationHiddenStore.instance.hiddenIdsForProfile(profile);
  final current = ids.toSet();
  if (hidden.isNotEmpty) {
    await unread.markSeen(profile: profile, ids: hidden);
  }
  await unread.retainForProfile(profile: profile, ids: current);
  return current.intersection(unread.unreadIdsForProfile(profile));
}
