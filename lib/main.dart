import 'package:device_preview/device_preview.dart';
import 'src/app/app.dart';
import 'src/core/app_preview.dart';
import 'src/core/localization/locale_controller.dart';
import 'src/core/native_back_button_bridge.dart';
import 'src/core/native_dock_bridge.dart';
import 'src/core/notifications/service/local_notification_service.dart';
import 'src/core/notifications/service/push_messaging_service.dart';
import 'src/core/notifications/store/notification_unread_store.dart';
import 'src/core/network/server_endpoint_store.dart';
import 'src/core/security/state/security_controller.dart';
import 'src/core/session/accounts/saved_account_runtime.dart';
import 'src/core/session/session.dart';
import 'src/core/theme/theme_controller.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await _runStartupStep('native back button bridge', () async {
    await NativeBackButtonBridge.instance.initialize();
  });
  await _runStartupStep('native dock bridge', () async {
    await NativeDockBridge.instance.initialize();
  });
  await _runStartupStep(
    'local notifications',
    LocalNotificationService.instance.initialize,
  );
  await _runStartupStep('server endpoint', ServerEndpointStore.instance.load);
  await _runStartupStep('saved accounts', () async {
    await SavedAccountRuntime.instance.initialize(
      baseUrl: ServerEndpointStore.instance.baseUrl,
    );
  });
  await _runStartupStep('session', AppSession.instance.load);
  await _runStartupStep(
    'notification unread store',
    NotificationUnreadStore.instance.load,
  );
  await _runStartupStep('security', SecurityController.instance.load);
  await _runStartupStep('theme', ThemeController.instance.load);
  await _runStartupStep('locale', LocaleController.instance.load);
  await _runStartupStep('platform helper', PlatformHelper.load);
  runApp(buildAppRoot());
  if (!kIsWeb) {
    unawaited(PushMessagingService.instance.initialize());
  }
}

@visibleForTesting
Widget buildAppRoot({bool? previewEnabled}) {
  final enabled = previewEnabled ?? AppPreview.enabled;
  if (!enabled) {
    return DevicePreview(
      enabled: false,
      builder: (_) => const ErpnextStockMobileApp(),
    );
  }

  return DevicePreview(
    enabled: true,
    defaultDevice: Devices.ios.iPhone13,
    tools: DevicePreview.defaultTools,
    builder: (_) => const ErpnextStockMobileApp(),
  );
}

Future<void> _runStartupStep(
  String label,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error, stackTrace) {
    debugPrint('startup step failed: $label -> $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
