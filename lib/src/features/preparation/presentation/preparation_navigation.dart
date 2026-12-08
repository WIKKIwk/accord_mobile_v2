import 'dart:async';

import 'package:flutter/material.dart';
import '../../../app/app_router.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/navigation/app_root_navigation.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/navigation/role_dock.dart';
import '../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../admin/presentation/widgets/admin_create_hub_sheet.dart';

enum PreparationWorkerTab {
  queue(AppRoutes.preparationWorkerQueue, 'Navbat',
      Icons.format_list_numbered_rounded),
  daily(AppRoutes.preparationWorkerDaily, 'Kunlik ish', Icons.today_outlined),
  profile(AppRoutes.profile, 'Profil', Icons.person_outline);

  const PreparationWorkerTab(this.route, this.label, this.icon);

  final String route;
  final String label;
  final IconData icon;
}

class PreparationWorkerDock extends StatelessWidget {
  const PreparationWorkerDock({super.key, required this.tab});

  final PreparationWorkerTab tab;

  @override
  Widget build(BuildContext context) {
    const tabs = [PreparationWorkerTab.queue, PreparationWorkerTab.profile];
    return RoleDock(
      compact: true,
      tightToEdges: true,
      showChat: false,
      selectionVisible: tab != PreparationWorkerTab.daily,
      selectedIndex: tab == PreparationWorkerTab.profile ? 1 : 0,
      destinations: [
        for (final entry in tabs)
          RoleDockDestination(
            id: entry.route,
            routeName: entry.route,
            label: entry.label,
            icon: entry.icon,
            selectedIcon: entry.icon,
            active: tab == entry,
            onTap: () =>
                AppRootNavigation.replaceRootRoute(context, entry.route),
          ),
      ],
    );
  }
}

class PreparationWorkerDrawer extends StatelessWidget {
  const PreparationWorkerDrawer({super.key, required this.tab});

  final PreparationWorkerTab tab;

  @override
  Widget build(BuildContext context) => RoleNavigationDrawer(
        selectedIndex: tab.index,
        selectedRouteName: tab.route,
        headerLabel: 'Tayyorlov bo‘limlari',
        onNavigate: (route) =>
            AppRootNavigation.replaceRootRoute(context, route),
        destinations: [
          for (final entry in PreparationWorkerTab.values)
            RoleNavigationDrawerDestination(
              label: entry.label,
              routeName: entry.route,
              icon: entry.icon,
              selectedIcon: entry.icon,
            ),
        ],
      );
}

class PreparationDock extends StatelessWidget {
  const PreparationDock({
    super.key,
    this.profile = false,
    this.showPrimaryFab = true,
    this.primaryFabActions,
  });
  final bool profile;
  final bool showPrimaryFab;
  final List<AdminFabMenuAction>? primaryFabActions;

  @override
  Widget build(BuildContext context) {
    final hasActions =
        showPrimaryFab && (primaryFabActions?.isNotEmpty ?? false);
    return ValueListenableBuilder<bool>(
      valueListenable: adminCreateHubMenuOpen,
      builder: (context, menuOpen, _) => RoleDock(
        compact: true,
        tightToEdges: true,
        selectionVisible: true,
        selectedIndex: profile ? (hasActions ? 2 : 1) : 0,
        primaryVisible: !menuOpen && hasActions,
        destinations: [
          RoleDockDestination(
              id: 'preparation-home',
              label: 'Tayyorlov',
              icon: Icons.science_outlined,
              selectedIcon: Icons.science,
              active: !profile,
              routeName: AppRoutes.preparation,
              onTap: () => AppRootNavigation.replaceRootRoute(
                  context, AppRoutes.preparation)),
          if (hasActions)
            RoleDockDestination(
              id: 'preparation-primary',
              label: 'Amallar',
              icon: Icons.add_rounded,
              selectedIcon: Icons.add_rounded,
              active: false,
              primary: true,
              onTap: () => showAdminCreateHubSheet(
                context,
                actions: primaryFabActions,
              ),
            ),
          RoleDockDestination(
              id: 'preparation-profile',
              label: 'Profil',
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              active: profile,
              routeName: AppRoutes.profile,
              onTap: () => AppRootNavigation.replaceRootRoute(
                  context, AppRoutes.profile)),
        ],
      ),
    );
  }
}

class PreparationDrawer extends StatefulWidget {
  const PreparationDrawer({
    super.key,
    this.profile = false,
    this.selectedRouteName,
    this.onNavigate,
    this.workersEnabled,
  });

  final bool profile;
  final String? selectedRouteName;
  final ValueChanged<String>? onNavigate;
  final bool? workersEnabled;

  @override
  State<PreparationDrawer> createState() => _PreparationDrawerState();
}

class _PreparationDrawerState extends State<PreparationDrawer> {
  Animation<double>? _drawerAnimation;
  String? _workersScope;
  bool _workersEnabled = false;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = AppShellDrawerScope.maybeOf(context)?.animation;
    if (_drawerAnimation == animation) return;
    _drawerAnimation?.removeStatusListener(_onDrawerStatus);
    _drawerAnimation = animation;
    animation?.addStatusListener(_onDrawerStatus);
    if (animation != null) _onDrawerStatus(animation.status);
  }

  void _onDrawerStatus(AnimationStatus status) {
    if ((status == AnimationStatus.forward ||
            status == AnimationStatus.completed && _workersScope == null) &&
        widget.workersEnabled == null &&
        AppRouter.canOpenRoute(AppRoutes.preparationWorkers)) {
      unawaited(_loadWorkerRequirement());
    }
  }

  Future<void> _loadWorkerRequirement() async {
    final request = ++_request;
    final scope = currentSessionReadScope();
    setState(() {
      _workersScope = scope;
      _workersEnabled = false;
    });
    try {
      final settings = await MobileApi.instance.preparationApparatusSettings();
      if (!mounted ||
          request != _request ||
          scope != currentSessionReadScope()) {
        return;
      }
      setState(() => _workersEnabled = settings?['worker_required'] == true);
    } catch (_) {
      // Keep the entry hidden when the server's setting is unavailable.
    }
  }

  @override
  void dispose() {
    _drawerAnimation?.removeStatusListener(_onDrawerStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final workersEnabled = widget.workersEnabled ??
        (_workersScope == currentSessionReadScope() && _workersEnabled);
    return RoleNavigationDrawer(
      selectedIndex: widget.profile ? 2 : 0,
      selectedRouteName: widget.selectedRouteName ??
          (widget.profile ? AppRoutes.profile : AppRoutes.preparation),
      headerLabel: 'Tayyorlov bo‘limlari',
      onNavigate: widget.onNavigate ??
          (route) => AppRootNavigation.replaceRootRoute(context, route),
      destinations: [
        const RoleNavigationDrawerDestination(
          label: 'Tayyorlov',
          icon: Icons.science_outlined,
          selectedIcon: Icons.science,
          routeName: AppRoutes.preparation,
        ),
        const RoleNavigationDrawerDestination(
          label: 'Ombor',
          icon: Icons.warehouse_outlined,
          selectedIcon: Icons.warehouse,
          routeName: AppRoutes.preparationWarehouse,
        ),
        if (AppRouter.canOpenRoute(AppRoutes.preparationTransfers))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Transfer va tarix'),
            icon: Icons.swap_horiz_outlined,
            selectedIcon: Icons.swap_horiz_rounded,
            routeName: AppRoutes.preparationTransfers,
          ),
        if (AppRouter.canOpenRoute(AppRoutes.supplySequence))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Buyurtmalar'),
            icon: Icons.format_list_numbered_outlined,
            selectedIcon: Icons.format_list_numbered_rounded,
            routeName: AppRoutes.supplySequence,
          ),
        if (AppRouter.canOpenRoute(AppRoutes.preparationWorkMap))
          RoleNavigationDrawerDestination(
            label: l10n.adminWorkMapNavTitle,
            icon: Icons.account_tree_outlined,
            selectedIcon: Icons.account_tree_rounded,
            routeName: AppRoutes.preparationWorkMap,
          ),
        if (AppRouter.canOpenRoute(AppRoutes.preparationProduction))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Ishlab chiqarish'),
            icon: Icons.precision_manufacturing_outlined,
            selectedIcon: Icons.precision_manufacturing,
            routeName: AppRoutes.preparationProduction,
          ),
        const RoleNavigationDrawerDestination(
          label: 'Formulalar',
          icon: Icons.functions_outlined,
          selectedIcon: Icons.functions_rounded,
          routeName: AppRoutes.preparationFormulas,
        ),
        if (AppRouter.canOpenRoute(AppRoutes.preparationApparatusWorkers))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Apparat va ishchilar'),
            icon: Icons.groups_outlined,
            selectedIcon: Icons.groups_rounded,
            routeName: AppRoutes.preparationApparatusWorkers,
          ),
        if (workersEnabled &&
            AppRouter.canOpenRoute(AppRoutes.preparationWorkers))
          RoleNavigationDrawerDestination(
            label: l10n.adminText('worker.tabs_workers'),
            icon: Icons.people_outline_rounded,
            selectedIcon: Icons.people_rounded,
            routeName: AppRoutes.preparationWorkers,
          ),
        const RoleNavigationDrawerDestination(
          icon: Icons.chat_bubble_outline_rounded,
          selectedIcon: Icons.chat_bubble_rounded,
          label: 'Chat',
          routeName: AppRoutes.chat,
        ),
        RoleNavigationDrawerDestination(
          label: l10n.profileTitle,
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          routeName: AppRoutes.profile,
        ),
      ],
    );
  }
}
