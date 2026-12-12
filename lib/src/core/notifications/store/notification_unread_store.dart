import '../../../features/shared/models/app_models.dart';
import 'notification_id_store.dart';

class NotificationUnreadStore extends NotificationIdStore {
  NotificationUnreadStore._() : super('notification_unread_v1');

  static final NotificationUnreadStore instance = NotificationUnreadStore._();

  Set<String> unreadIdsForProfile(SessionProfile? profile) => snapshot(profile);

  Future<void> markUnread({
    required SessionProfile? profile,
    required Iterable<String> ids,
  }) =>
      addIds(profile, ids);

  bool hasUnreadForProfile(SessionProfile? profile) => hasIds(profile);

  Future<void> markSeen({
    required SessionProfile? profile,
    required Iterable<String> ids,
  }) async {
    await removeIds(profile, ids);
  }

  Future<Set<String>> consumeUnread({
    required SessionProfile? profile,
    required Iterable<String> ids,
  }) =>
      removeIds(profile, ids);

  Future<void> retainForProfile({
    required SessionProfile? profile,
    required Iterable<String> ids,
  }) async {
    await removeIds(profile, ids, retain: true);
  }
}
