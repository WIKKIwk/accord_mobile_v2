import 'package:flutter/material.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/cards/summary_card.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../logic/management_home_access.dart';

const double kHomeMenuInset = 4;

class HomeActionList extends StatelessWidget {
  const HomeActionList({
    super.key,
    required this.access,
    required this.onOpenRoute,
  });

  final ManagementHomeAccess access;

  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final actions = _homeActions(context, access);
    return M3SegmentSpacedColumn(
      padding: const EdgeInsets.symmetric(
        horizontal: kHomeMenuInset,
      ),
      children: [
        for (var i = 0; i < actions.length; i++)
          _HomeActionCard(
            slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
              i,
              actions.length,
            ),
            action: actions[i],
            showIcon: access.showActionIcons,
            onTap: () => onOpenRoute(actions[i].routeName),
          ),
      ],
    );
  }
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.slot,
    required this.action,
    required this.showIcon,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final _HomeAction action;
  final bool showIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: slot == M3SegmentVerticalSlot.middle
          ? M3SegmentedListGeometry.cornerMiddle
          : M3SegmentedListGeometry.cornerLarge,
      backgroundColor: scheme.surfaceContainerLowest,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            if (showIcon) ...[
              Icon(action.icon, size: 23, color: scheme.onSurfaceVariant),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(action.title, style: theme.textTheme.titleMedium),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeAction {
  const _HomeAction({
    required this.title,
    required this.icon,
    required this.routeName,
  });

  final String title;
  final IconData icon;
  final String routeName;
}

List<_HomeAction> _homeActions(
  BuildContext context,
  ManagementHomeAccess access,
) {
  final l10n = context.l10n;
  final candidates = [
    _HomeAction(
      title: l10n.adminCreateItemTitle,
      icon: Icons.inventory_2_outlined,
      routeName: AppRoutes.adminItemCreate,
    ),
    _HomeAction(
      title: l10n.adminProductsTitle,
      icon: Icons.grid_view_rounded,
      routeName: AppRoutes.adminItemBulkMove,
    ),
    _HomeAction(
      title: l10n.adminWarehousesNavTitle,
      icon: Icons.warehouse_rounded,
      routeName: AppRoutes.adminWarehouses,
    ),
    _HomeAction(
      title: l10n.adminFactoryStatesNavTitle,
      icon: Icons.add_location_alt_outlined,
      routeName: AppRoutes.adminFactoryLocations,
    ),
    _HomeAction(
      title: l10n.adminText('home.inventory_transfer'),
      icon: Icons.swap_horiz_rounded,
      routeName: AppRoutes.inventoryMovements,
    ),
    _HomeAction(
      title: l10n.adminCreateItemGroupTitle,
      icon: Icons.account_tree_outlined,
      routeName: AppRoutes.adminItemGroupCreate,
    ),
    _HomeAction(
      title: l10n.adminCreateUserTitle,
      icon: Icons.group_add_outlined,
      routeName: AppRoutes.adminUserCreate,
    ),
    _HomeAction(
      title: l10n.adminUsersTitle,
      icon: Icons.groups_outlined,
      routeName: AppRoutes.adminSuppliers,
    ),
    _HomeAction(
      title: l10n.adminRolesTitle,
      icon: Icons.admin_panel_settings_outlined,
      routeName: AppRoutes.adminRoles,
    ),
    _HomeAction(
      title: l10n.adminTelegramTitle,
      icon: Icons.telegram,
      routeName: AppRoutes.adminTelegram,
    ),
    _HomeAction(
      title: l10n.adminQuickOrdersTitle,
      icon: Icons.list_alt_rounded,
      routeName: AppRoutes.adminCalculateOrders,
    ),
    _HomeAction(
      title: l10n.adminText('home.raw_material_microns'),
      icon: Icons.straighten_rounded,
      routeName: AppRoutes.adminCalculateMaterials,
    ),
    _HomeAction(
      title: l10n.adminProductionMapTestTitle,
      icon: Icons.schema_rounded,
      routeName: AppRoutes.adminProductionMapTest,
    ),
    _HomeAction(
      title: l10n.adminEquipmentNavTitle,
      icon: Icons.precision_manufacturing_rounded,
      routeName: AppRoutes.adminApparatusSettings,
    ),
    _HomeAction(
      title: l10n.adminRawMaterialRulesNavTitle,
      icon: Icons.rule_rounded,
      routeName: AppRoutes.adminRawMaterialSettings,
    ),
    _HomeAction(
      title: l10n.adminWorkMapNavTitle,
      icon: Icons.account_tree_outlined,
      routeName: AppRoutes.adminProductionMapOrders,
    ),
    _HomeAction(
      title: l10n.adminSemiFinishedProductsNavTitle,
      icon: Icons.inventory_2_outlined,
      routeName: AppRoutes.adminWipBatches,
    ),
    _HomeAction(
      title: l10n.adminText('home.gscale'),
      icon: Icons.scale_outlined,
      routeName: AppRoutes.gscaleMode,
    ),
    _HomeAction(
      title: l10n.adminErpSettingsTitle,
      icon: Icons.settings_outlined,
      routeName: AppRoutes.adminSettings,
    ),
    _HomeAction(
      title: l10n.productionText('paddon.management.settings.title'),
      icon: Icons.tune_rounded,
      routeName: AppRoutes.adminAdditionalSettings,
    ),
    _HomeAction(
      title: l10n.adminText('emergency_reset.title'),
      icon: Icons.delete_sweep_outlined,
      routeName: AppRoutes.adminEmergencyReset,
    ),
    _HomeAction(
      title: l10n.adminActivityTitle,
      icon: Icons.history_outlined,
      routeName: AppRoutes.adminActivity,
    ),
    _HomeAction(
      title: l10n.adminServerStatusNavTitle,
      icon: Icons.monitor_heart_outlined,
      routeName: AppRoutes.adminServerMonitor,
    ),
  ];
  return candidates
      .where((action) => access.showsAction(action.routeName))
      .toList(growable: false);
}

class _HomeShortcut {
  const _HomeShortcut({required this.title, required this.routeName});

  final String title;
  final String routeName;
}

/// Uy sahifasidagi shortcut'lar: Zavod kartasi (eng tepada),
/// Tezkor buyurtmalar, Buyurtma ochish, Ish xaritasi (oxirida).
/// Har biri capability bo'yicha ko'rinadi.
class HomeShortcutList extends StatelessWidget {
  const HomeShortcutList({
    super.key,
    required this.access,
    required this.onOpenRoute,
  });

  final ManagementHomeAccess access;

  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shortcuts = [
      _HomeShortcut(
        title: l10n.adminFactoryMapNavTitle,
        routeName: AppRoutes.adminFactoryMap,
      ),
      _HomeShortcut(
        title: l10n.adminQuickOrdersTitle,
        routeName: AppRoutes.adminCalculateOrders,
      ),
      _HomeShortcut(
        title: l10n.adminOpenOrderTitle,
        routeName: AppRoutes.adminCalculate,
      ),
      _HomeShortcut(
        title: l10n.adminWorkMapNavTitle,
        routeName: AppRoutes.adminProductionMapOrders,
      ),
    ].where((s) => access.canOpenRoute(s.routeName)).toList(growable: false);
    final scheme = Theme.of(context).colorScheme;
    return M3SegmentSpacedColumn(
      padding: const EdgeInsets.symmetric(
        horizontal: kHomeMenuInset,
      ),
      children: [
        for (var i = 0; i < shortcuts.length; i++)
          SummaryCard(
            slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
              i,
              shortcuts.length,
            ),
            cornerRadius: (i == 0 || i == shortcuts.length - 1)
                ? M3SegmentedListGeometry.cornerLarge
                : M3SegmentedListGeometry.cornerMiddle,
            backgroundColor: scheme.surfaceContainerLowest,
            title: shortcuts[i].title,
            value: '',
            onTap: () => onOpenRoute(shortcuts[i].routeName),
            elevation: 4,
          ),
      ],
    );
  }
}
