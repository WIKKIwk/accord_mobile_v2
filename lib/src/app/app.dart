import '../core/widgets/navigation/dock_gesture_overlay.dart';
import '../core/theme/app_theme.dart';
import '../core/app_preview.dart';
import '../core/localization/app_localizations.dart';
import '../core/localization/locale_controller.dart';
import '../core/native_back_button_bridge.dart';
import '../core/native_dock_bridge.dart';
import '../core/navigation/app_root_navigation.dart';
import '../core/navigation/profile_route_overlay_notifier.dart';
import '../core/network/network_requirement_runtime.dart';
import '../core/notifications/runtime/notification_runtime.dart';
import '../core/production/production_queue_warm_runtime.dart';
import '../core/inventory/inventory_live_runtime.dart';
import '../core/widgets/scanner/reliable_mobile_scanner.dart';
import '../core/security/gate/app_lock_gate.dart';
import '../features/chat/runtime/chat_runtime.dart';
import '../features/preparation/presentation/preparation_navigation.dart';
import '../core/theme/theme_controller.dart';
import '../core/update/app_update_runtime.dart';
import 'app_router.dart';
import 'package:device_preview/device_preview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

class ErpnextStockMobileApp extends StatelessWidget {
  const ErpnextStockMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        ThemeController.instance,
        LocaleController.instance,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: AppLocalizations(LocaleController.instance.locale).appTitle,
          debugShowCheckedModeBanner: false,
          navigatorKey: NativeBackButtonBridge.instance.navigatorKey,
          navigatorObservers: [
            AppRootNavigation.navigatorObserver,
            reliableScannerRouteObserver,
            NativeBackButtonBridge.instance,
            NativeDockBridge.instance,
            ProfileRouteOverlayObserver.instance,
          ],
          locale: AppPreview.enabled
              ? DevicePreview.locale(context)
              : LocaleController.instance.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) {
            Widget current = child ?? const SizedBox.shrink();
            if (AppPreview.enabled) {
              current = DevicePreview.appBuilder(context, current);
            }
            final brightness = Theme.of(context).brightness;
            final overlayStyle = brightness == Brightness.dark
                ? SystemUiOverlayStyle.light.copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                  )
                : SystemUiOverlayStyle.dark.copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarContrastEnforced: false,
                  );
            current = AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: current,
            );
            final wrapped = AppUpdateRuntime(
              child: DockGestureOverlay(
                child: NetworkRequirementRuntime(
                  child: ChatRuntime(
                    child: InventoryLiveRuntime(
                      child: ProductionQueueWarmRuntime(
                        child: NotificationRuntime(
                          child: AppLockGate(
                            child: PreparationWorkersNavigation(child: current),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            return Localizations.override(
              context: context,
              locale: LocaleController.instance.locale,
              child: wrapped,
            );
          },
          theme: AppTheme.light(ThemeController.instance.variant),
          darkTheme: AppTheme.dark(ThemeController.instance.variant),
          themeMode: ThemeController.instance.themeMode,
          scrollBehavior: const _AppScrollBehavior(),
          onGenerateRoute: AppRouter.onGenerateRoute,
          initialRoute: AppPreview.startDirectPreviewRoute &&
                  AppPreview.initialRouteOverride != null
              ? AppPreview.initialRouteOverride!
              : AppRoutes.login,
        );
      },
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: RangeMaintainingScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
