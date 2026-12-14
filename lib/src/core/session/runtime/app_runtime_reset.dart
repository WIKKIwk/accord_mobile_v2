import '../../../features/management/state/management_overview_store.dart';
import '../../../features/production/state/order_page_cache.dart';
import '../../../features/customer/state/customer_store.dart';
import '../../../features/chat/state/chat_store.dart';
import '../../../features/shared/data/profile_avatar_cache.dart';
import '../../../features/shared/data/profile_cover_cache.dart';
import '../../../features/shared/models/app_models.dart';
import '../../../features/supplier/state/supplier_store.dart';
import '../../../features/werka/state/werka_notification_store.dart';
import '../../../features/werka/state/werka_store.dart';
import '../../notifications/store/customer_delivery_runtime_store.dart';
import '../../notifications/store/notification_hidden_store.dart';
import '../../notifications/store/notification_unread_store.dart';
import '../../notifications/store/supplier_runtime_store.dart';
import '../../notifications/store/werka_runtime_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import '../../cache/order_image_cache.dart';
import '../../api/mobile_api.dart';
import '../../cache/production_snapshot_store.dart';
import '../../production/worker_queue_warm_store.dart';
import '../../inventory/inventory_view_store.dart';
import '../../../features/production/state/sequence_warm_store.dart';
import '../../../features/production/state/calculate_order_store.dart';

class AppRuntimeReset {
  AppRuntimeReset._();

  static final AppRuntimeReset instance = AppRuntimeReset._();

  Future<void> resetSessionScopedState({
    required SessionProfile? previousProfile,
    bool preserveLegacyLoginCredentials = false,
  }) async {
    CalculateOrderTemplateStore.instance.reset();
    ProductionSequenceWarmStore.instance.configure(scope: null, foreground: false);
    WorkerQueueWarmStore.instance.reset();
    InventoryViewStore.instance.reset();
    QolipCatalogStore.instance.reset();
    ProductionOrderPageCache.instance.clear();
    await ProductionSnapshotStore.instance.clear();
    CustomerStore.instance.clear();
    if (previousProfile != null) {
      await ChatStore.instance.clearPendingMediaForProfile(previousProfile);
    }
    ChatStore.instance.clearMemory();
    SupplierStore.instance.clear();
    WerkaStore.instance.clear();
    WerkaNotificationStore.instance.clear();
    ManagementOverviewStore.instance.clear();
    CustomerDeliveryRuntimeStore.instance.clear();
    SupplierRuntimeStore.instance.clear();
    WerkaRuntimeStore.instance.clear();
    await NotificationUnreadStore.instance.clearAll();
    await NotificationHiddenStore.instance.clearAll();
    if (previousProfile != null) {
      await ProfileAvatarCache.clearForProfile(previousProfile);
      await ProfileCoverCache.clearForProfile(previousProfile);
    }
    await ProfileAvatarCache.clearAll();
    await ProfileCoverCache.clearAll();
    await OrderImageCache.instance.clear();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    for (final key in keys) {
      final isLegacyLoginCredential =
          key == 'last_login_phone' || key == 'last_login_code';
      if (key.startsWith('notification_snapshot_v1:') ||
          key == 'cache_customer_notifications' ||
          key == 'cache_werka_notifications' ||
          (isLegacyLoginCredential && !preserveLegacyLoginCredentials) ||
          key.startsWith('profile_avatar_bytes_') ||
          key.startsWith('profile_avatar_url_') ||
          key.startsWith('profile_cover_bytes_')) {
        await prefs.remove(key);
      }
    }
  }
}
