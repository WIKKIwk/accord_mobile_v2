import '../../../features/shared/models/app_models.dart';
import 'notification_id_store.dart';

class NotificationHiddenStore extends NotificationIdStore {
  NotificationHiddenStore._() : super('notification_hidden_v1');

  static final NotificationHiddenStore instance = NotificationHiddenStore._();

  Set<String> hiddenIdsForProfile(SessionProfile? profile) => snapshot(profile);

  Future<void> hideAll({
    required SessionProfile? profile,
    required Iterable<String> ids,
  }) =>
      addIds(profile, ids);
}
