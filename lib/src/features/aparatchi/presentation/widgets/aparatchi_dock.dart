import 'dart:async';

import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/navigation/app_root_navigation.dart';
import '../../../../core/native_dock_bridge.dart';
import '../../../../core/session/session.dart';
import '../../../../core/widgets/navigation/role_dock.dart';
import '../../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../management/presentation/widgets/director_dock.dart';
import '../../../shared/models/app_models.dart';
import 'package:material_ui/material_ui.dart';

enum AparatchiDockTab { home, profile }

class AparatchiDock extends StatelessWidget {
  const AparatchiDock({
    super.key,
    required this.activeTab,
    this.onTabSelected,
    this.compact = true,
    this.tightToEdges = true,
    this.showPrimaryFab = true,
    this.onQrScanRequested,
    this.primaryActions,
    this.homeRoute = AppRoutes.apparatusQueue,
  });

  final String homeRoute;
  final AparatchiDockTab? activeTab;
  final ValueChanged<AparatchiDockTab>? onTabSelected;
  final bool compact;
  final bool tightToEdges;
  final bool showPrimaryFab;
  final Future<void> Function()? onQrScanRequested;
  final List<FabMenuAction>? primaryActions;

  @override
  Widget build(BuildContext context) {
    if (AppSession.instance.profile?.role == UserRole.director) {
      final l10n = context.l10n;
      final actions = primaryActions ??
          [
            FabMenuAction(
              title: l10n.productionText('worker.action.scan'),
              icon: Icons.qr_code_scanner_rounded,
              onTap: () {
                final callback = onQrScanRequested;
                if (callback != null) {
                  unawaited(callback());
                  return;
                }
                AppRootNavigation.replaceRootRoute(
                  context,
                  AppRoutes.adminProgressQrScan,
                );
              },
            ),
            FabMenuAction(
              title: l10n.productionText('worker.daily'),
              icon: Icons.today_rounded,
              onTap: () => AppRootNavigation.replaceRootRoute(
                context,
                AppRoutes.apparatusDailyWork,
              ),
            ),
            FabMenuAction(
              title: l10n.productionText('worker.paddons'),
              icon: Icons.inventory_2_rounded,
              onTap: () => AppRootNavigation.replaceRootRoute(
                context,
                AppRoutes.apparatusPaddons,
              ),
            ),
          ];
      return DirectorDock(
        compact: compact,
        tightToEdges: tightToEdges,
        showPrimaryFab: showPrimaryFab && actions.isNotEmpty,
        primaryLabel: l10n.productionText('worker.actions'),
        primaryFabActions: actions,
      );
    }
    return AnimatedBuilder(
      animation: NativeDockBridge.instance,
      builder: (context, _) {
        final l10n = context.l10n;
        final bool selectionVisible = activeTab != null;
        final int selectedIndex = switch (activeTab) {
          AparatchiDockTab.home => 0,
          AparatchiDockTab.profile => 2,
          null => 0,
        };

        void handleSelection(int index) {
          if (index == 0) {
            if (activeTab == AparatchiDockTab.home) {
              return;
            }
            if (onTabSelected != null) {
              onTabSelected!(AparatchiDockTab.home);
            } else {
              AppRootNavigation.replaceRootRoute(
                context,
                homeRoute,
              );
            }
            return;
          }
          if (index == 1) {
            showDockActionMenu(
              context,
              actions: primaryActions ?? [
                FabMenuAction(
                  title: l10n.productionText('worker.action.scan'),
                  icon: Icons.qr_code_scanner_rounded,
                  onTap: () {
                    final callback = onQrScanRequested;
                    if (callback != null) {
                      unawaited(callback());
                      return;
                    }
                    AppRootNavigation.replaceRootRoute(
                      context,
                      AppRoutes.adminProgressQrScan,
                    );
                  },
                ),
                FabMenuAction(
                  title: l10n.productionText('worker.daily'),
                  icon: Icons.today_rounded,
                  onTap: () => AppRootNavigation.replaceRootRoute(
                    context,
                    AppRoutes.apparatusDailyWork,
                  ),
                ),
                FabMenuAction(
                  title: l10n.productionText('worker.paddons'),
                  icon: Icons.inventory_2_rounded,
                  onTap: () => AppRootNavigation.replaceRootRoute(
                    context,
                    AppRoutes.apparatusPaddons,
                  ),
                ),
              ],
            );
            return;
          }
          if (index == 2) {
            if (activeTab == AparatchiDockTab.profile) {
              return;
            }
            if (onTabSelected != null) {
              onTabSelected!(AparatchiDockTab.profile);
            } else {
              AppRootNavigation.replaceRootRoute(context, AppRoutes.profile);
            }
          }
        }

        return ValueListenableBuilder<bool>(
          valueListenable: dockActionMenuOpen,
          builder: (context, menuOpen, _) {
            return RoleDock(
              compact: compact,
              tightToEdges: tightToEdges,
              selectionVisible: selectionVisible,
              selectedIndex: selectedIndex,
              primaryVisible: !menuOpen && showPrimaryFab,
              destinations: [
                RoleDockDestination(
                  id: 'aparatchi-home',
                  label: l10n.homeNavTitle,
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_filled,
                  active: activeTab == AparatchiDockTab.home,
                  routeName:
                      onTabSelected == null ? homeRoute : null,
                  replaceStack: onTabSelected == null,
                  onTap: () => handleSelection(0),
                ),
                RoleDockDestination(
                  id: 'aparatchi-primary',
                  label: l10n.productionText('worker.actions'),
                  icon: Icons.add_rounded,
                  selectedIcon: Icons.add_rounded,
                  active: false,
                  primary: true,
                  onTap: () => handleSelection(1),
                ),
                RoleDockDestination(
                  id: 'aparatchi-profile',
                  label: l10n.profileTitle,
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  active: activeTab == AparatchiDockTab.profile,
                  routeName: onTabSelected == null ? AppRoutes.profile : null,
                  replaceStack: onTabSelected == null,
                  onTap: () => handleSelection(2),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
