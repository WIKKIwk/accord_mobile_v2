import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../../../app/access/route_access.dart';
import '../../../app/access/role_routes.dart';
import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/navigation/app_root_navigation.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/navigation/role_dock.dart';
import '../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../management/presentation/widgets/director_dock.dart';
import '../../shared/models/app_models.dart';

const directorSectionRoute = '/director-section';

enum PreparationWorkerTab {
  queue(AppRoutes.preparationWorkerQueue, 'Navbat',
      Icons.format_list_numbered_rounded),
  daily(AppRoutes.preparationWorkerDaily, 'Kunlik ish', Icons.today_outlined),
  dailyWaste(AppRoutes.workerDailyWaste, 'Kunlik chiqindi',
      Icons.delete_outline_rounded),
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
      selectionVisible: tabs.contains(tab),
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

class PreparationWorkersNavigation extends StatefulWidget {
  const PreparationWorkersNavigation({super.key, required this.child});

  final Widget child;

  static void update(BuildContext context, bool enabled) {
    context
        .getInheritedWidgetOfExactType<_PreparationWorkersNavigationScope>()
        ?.update(enabled);
  }

  @override
  State<PreparationWorkersNavigation> createState() =>
      _PreparationWorkersNavigationState();
}

class _PreparationWorkersNavigationState
    extends State<PreparationWorkersNavigation> {
  String _scope = currentSessionReadScope();
  late Future<bool> _workersEnabled = _loadWorkerRequirement();
  bool? _updatedWorkerRequirement;

  @override
  void initState() {
    super.initState();
    AppSession.instance.revision.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    final scope = currentSessionReadScope();
    if (scope == _scope) return;
    setState(() {
      _scope = scope;
      _updatedWorkerRequirement = null;
      _workersEnabled = _loadWorkerRequirement();
    });
  }

  Future<bool> _loadWorkerRequirement() async {
    if (!RouteAccess.canOpen(AppRoutes.preparationWorkers)) return false;
    try {
      final settings = await MobileApi.instance.preparationApparatusSettings();
      return settings?['worker_required'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    AppSession.instance.revision.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _workersEnabled,
      builder: (context, snapshot) => _PreparationWorkersNavigationScope(
        enabled: _updatedWorkerRequirement ??
            (snapshot.connectionState == ConnectionState.done &&
                snapshot.data == true),
        update: (enabled) =>
            setState(() => _updatedWorkerRequirement = enabled),
        child: widget.child,
      ),
    );
  }
}

class _PreparationWorkersNavigationScope extends InheritedWidget {
  const _PreparationWorkersNavigationScope({
    required this.enabled,
    required this.update,
    required super.child,
  });

  final bool enabled;
  final ValueChanged<bool> update;

  @override
  bool updateShouldNotify(_PreparationWorkersNavigationScope oldWidget) =>
      enabled != oldWidget.enabled;
}

class PreparationDock extends StatelessWidget {
  const PreparationDock({
    super.key,
    this.profile = false,
    this.selectedRouteName,
    this.showPrimaryFab = true,
    this.primaryFabActions,
  });
  final bool profile;
  final String? selectedRouteName;
  final bool showPrimaryFab;
  final List<FabMenuAction>? primaryFabActions;

  @override
  Widget build(BuildContext context) {
    if (AppSession.instance.profile?.role == UserRole.director) {
      final actions = primaryFabActions;
      return DirectorDock(
        showPrimaryFab: showPrimaryFab && actions != null && actions.isNotEmpty,
        primaryFabActions: actions,
      );
    }
    final workerNavigation = context.dependOnInheritedWidgetOfExactType<
        _PreparationWorkersNavigationScope>();
    final workersEnabled = workerNavigation?.enabled == true &&
        RouteAccess.canOpen(AppRoutes.preparationWorkers);
    final actions = primaryFabActions;
    final hasActions = showPrimaryFab && actions != null && actions.isNotEmpty;
    final workersSelected =
        workersEnabled && selectedRouteName == AppRoutes.preparationWorkers;
    final destinations = [
      RoleDockDestination(
        id: 'preparation-home',
        label: 'Tayyorlov',
        icon: Icons.science_outlined,
        selectedIcon: Icons.science,
        active: !profile && !workersSelected,
        routeName: AppRoutes.preparation,
        onTap: () {
          if (AppSession.instance.preparationWorkspace != null) {
            Navigator.of(context).popUntil((r) => r.isFirst || r.settings.name == directorSectionRoute);
          } else {
            AppRootNavigation.replaceRootRoute(context, AppRoutes.preparation);
          }
        },
      ),
      if (hasActions)
        RoleDockDestination(
          id: 'preparation-primary',
          label: 'Amallar',
          icon: Icons.add_rounded,
          selectedIcon: Icons.add_rounded,
          active: false,
          primary: true,
          onTap: () => showDockActionMenu(
            context,
            actions: actions,
          ),
        ),
      if (workersEnabled)
        RoleDockDestination(
          id: 'preparation-workers',
          label: context.l10n.adminText('worker.tabs_workers'),
          icon: Icons.people_outline_rounded,
          selectedIcon: Icons.people_rounded,
          active: workersSelected,
          routeName: AppRoutes.preparationWorkers,
          onTap: () => AppRootNavigation.replaceRootRoute(
              context, AppRoutes.preparationWorkers),
        ),
      RoleDockDestination(
        id: 'preparation-profile',
        label: 'Profil',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        active: profile,
        routeName: AppRoutes.profile,
        onTap: () =>
            AppRootNavigation.replaceRootRoute(context, AppRoutes.profile),
      ),
    ];
    return ValueListenableBuilder<bool>(
      valueListenable: dockActionMenuOpen,
      builder: (context, menuOpen, _) => RoleDock(
        compact: true,
        tightToEdges: true,
        selectionVisible: true,
        selectedIndex:
            destinations.indexWhere((destination) => destination.active),
        primaryVisible: !menuOpen && hasActions,
        destinations: destinations,
      ),
    );
  }
}

List<RoleNavigationDrawerDestination> preparationDestinations(
  AppLocalizations l10n, {
  bool director = false,
}) {
  return [
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Buyurtmalar va bichim'),
      icon: Icons.format_list_numbered_outlined,
      selectedIcon: Icons.format_list_numbered_rounded,
      routeName: AppRoutes.supplySequence,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.preparationQueueTitle,
      icon: Icons.precision_manufacturing_outlined,
      selectedIcon: Icons.precision_manufacturing_rounded,
      routeName: AppRoutes.preparationWorkMap,
    ),
    const RoleNavigationDrawerDestination(
      label: 'Opening WIP',
      icon: Icons.add_box_outlined,
      selectedIcon: Icons.add_box_rounded,
      routeName: AppRoutes.preparationOpeningWip,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Ishlab chiqarish jurnali'),
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      routeName: AppRoutes.preparationProduction,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Ombor qoldiqlari'),
      icon: Icons.warehouse_outlined,
      selectedIcon: Icons.warehouse,
      routeName: AppRoutes.preparationWarehouse,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Ombor harakatlari'),
      icon: Icons.swap_horiz_outlined,
      selectedIcon: Icons.swap_horiz_rounded,
      routeName: AppRoutes.preparationTransfers,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Paddonlar'),
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
      routeName: AppRoutes.preparationPaddons,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Xomashyo katalogi'),
      icon: Icons.category_outlined,
      selectedIcon: Icons.category,
      routeName: AppRoutes.preparationMaterials,
    ),
    RoleNavigationDrawerDestination(
      label: l10n.uiText('Formulalar'),
      icon: Icons.functions_outlined,
      selectedIcon: Icons.functions_rounded,
      routeName: AppRoutes.preparationFormulas,
    ),
  ].where((entry) => director
      ? directorPreparationCards.contains(entry.routeName)
      : RouteAccess.canOpen(entry.routeName)).toList();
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
        RouteAccess.canOpen(AppRoutes.preparationWorkers)) {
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
    if (AppSession.instance.preparationWorkspace != null) {
      return RoleNavigationDrawer(
        selectedIndex: 0,
        selectedRouteName: widget.selectedRouteName,
        headerLabel: 'Tayyorlov bo‘limlari',
        onNavigate: (route) => Navigator.of(context).pushNamed(route),
        destinations: preparationDestinations(l10n, director: true),
      );
    }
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
        ...preparationDestinations(l10n),
        if (RouteAccess.canOpen(AppRoutes.preparationApparatusWorkers))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Apparat sozlamalari'),
            icon: Icons.precision_manufacturing_outlined,
            selectedIcon: Icons.precision_manufacturing_rounded,
            routeName: AppRoutes.preparationApparatusWorkers,
          ),
        if (RouteAccess.canOpen(AppRoutes.preparationAdditionalSettings))
          RoleNavigationDrawerDestination(
            label: l10n.uiText('Qo‘shimcha sozlamalar'),
            icon: Icons.tune_outlined,
            selectedIcon: Icons.tune_rounded,
            routeName: AppRoutes.preparationAdditionalSettings,
          ),
        if (workersEnabled &&
            RouteAccess.canOpen(AppRoutes.preparationWorkers))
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
