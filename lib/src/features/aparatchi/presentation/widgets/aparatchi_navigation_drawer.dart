import 'dart:async';

import '../../../../app/access/route_access.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/resilient_api_read.dart';
import '../../../../core/session/session_read_scope.dart';
import '../../../../core/session/state/app_session.dart';
import '../../../../core/widgets/navigation/role_navigation_drawer.dart';
import '../../../production/logic/canonical_apparatus_groups.dart';
import '../../../shared/models/app_models.dart';
import '../../../paddons/logic/paddon_scope.dart';
import 'package:material_ui/material_ui.dart';

class AparatchiNavigationDrawer extends StatefulWidget {
  const AparatchiNavigationDrawer({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    this.selectedRouteName,
    this.apparatusLoader,
  });

  final int selectedIndex;
  final ValueChanged<String> onNavigate;
  final String? selectedRouteName;
  final Future<List<AdminApparatus>> Function()? apparatusLoader;

  @override
  State<AparatchiNavigationDrawer> createState() =>
      _AparatchiNavigationDrawerState();
}

class _AparatchiNavigationDrawerState extends State<AparatchiNavigationDrawer>
    with WidgetsBindingObserver {
  static const _retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  List<AdminApparatus> _apparatus = const [];
  late String _scope;
  Object? _catalogRead;
  Timer? _retryTimer;
  int _retryAttempt = 0;
  bool _catalogFailed = false;

  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  bool get _canReadCatalog {
    final session = AppSession.instance;
    final profile = session.profile;
    return session.isLoggedIn &&
        profile != null &&
        profile.role.isApparatusOperator &&
        profile.assignedApparatus.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _scope = currentSessionReadScope();
    WidgetsBinding.instance.addObserver(this);
    AppSession.instance.revision.addListener(_sessionChanged);
    _refreshCatalog();
  }

  void _sessionChanged() {
    final scope = currentSessionReadScope();
    if (_scope == scope) {
      if (_catalogFailed) _refreshCatalog();
      return;
    }
    setState(() {
      _scope = scope;
      _apparatus = const [];
    });
    _resetCatalogRead();
    _refreshCatalog();
  }

  @override
  void didUpdateWidget(covariant AparatchiNavigationDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.apparatusLoader != widget.apparatusLoader) {
      _resetCatalogRead();
      _refreshCatalog();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshCatalog();
    } else {
      _cancelRetry();
    }
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void _resetCatalogRead() {
    _cancelRetry();
    _catalogRead = null;
    _retryAttempt = 0;
    _catalogFailed = false;
  }

  void _refreshCatalog() {
    if (!_foreground || !_canReadCatalog || _catalogRead != null) return;
    _cancelRetry();
    final request = Object();
    _catalogRead = request;
    unawaited(_readCatalog(request, _scope));
  }

  Future<void> _readCatalog(Object request, String scope) async {
    bool isCurrent() =>
        mounted &&
        identical(_catalogRead, request) &&
        scope == currentSessionReadScope();
    try {
      final catalog = await (widget.apparatusLoader?.call() ??
          MobileApi.instance.adminApparatus(limit: 10000));
      if (!isCurrent()) return;
      _catalogFailed = false;
      _retryAttempt = 0;
      setState(() => _apparatus = catalog);
    } catch (error) {
      if (!isCurrent()) return;
      _catalogFailed = true;
      final status = error is MobileApiException ? error.statusCode : null;
      final transient = isTransientApiReadFailure(error) ||
          status == 408 ||
          status == 429 ||
          (status != null && status >= 500);
      if (transient && _foreground) {
        _retryTimer = Timer(_retryDelays[_retryAttempt], _refreshCatalog);
        if (_retryAttempt < _retryDelays.length - 1) _retryAttempt++;
      } else if (!transient && _apparatus.isNotEmpty) {
        setState(() => _apparatus = const []);
      }
    } finally {
      if (identical(_catalogRead, request)) _catalogRead = null;
    }
  }

  @override
  void dispose() {
    _cancelRetry();
    WidgetsBinding.instance.removeObserver(this);
    AppSession.instance.revision.removeListener(_sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profile = AppSession.instance.profile;
    final showDailyWork = profile != null &&
        profile.role.isApparatusOperator &&
        profile.assignedApparatus.any(
          isCanonicalApparatusId,
        );
    final catalog = _scope == currentSessionReadScope() && _canReadCatalog
        ? _apparatus
        : const <AdminApparatus>[];
    return RoleNavigationDrawer(
      selectedIndex: widget.selectedIndex,
      selectedRouteName: widget.selectedRouteName,
      onNavigate: widget.onNavigate,
      destinations: [
        RoleNavigationDrawerDestination(
          icon: Icons.view_list_outlined,
          selectedIcon: Icons.view_list_rounded,
          label: l10n.monitoringNavTitle,
          routeName: AppRoutes.apparatusQueue,
        ),
        if (profile?.role == UserRole.rezkaMaster) ...[
          RoleNavigationDrawerDestination(
            icon: Icons.groups_outlined,
            selectedIcon: Icons.groups,
            label: l10n.adminText('worker.title'),
            routeName: AppRoutes.adminWorkerSettings,
          ),
          RoleNavigationDrawerDestination(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: l10n.productionText('paddon.management.settings.title'),
            routeName: AppRoutes.adminAdditionalSettings,
          ),
        ],
        if (showDailyWork)
          RoleNavigationDrawerDestination(
            icon: Icons.today_outlined,
            selectedIcon: Icons.today_rounded,
            label: l10n.productionText('worker.daily'),
            routeName: AppRoutes.apparatusDailyWork,
          ),
        if (RouteAccess.canOpen(AppRoutes.workerDailyWaste))
          const RoleNavigationDrawerDestination(
            icon: Icons.delete_outline_rounded,
            selectedIcon: Icons.delete_rounded,
            label: 'Kunlik chiqindi',
            routeName: AppRoutes.workerDailyWaste,
          ),
        for (final apparatus in assignedPaddonApparatus(
          catalog,
          profile?.assignedApparatus ?? const [],
        ))
          RoleNavigationDrawerDestination(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2_rounded,
            label: apparatusPaddonsTitle(l10n, apparatus.name),
            routeName: apparatusPaddonsRoute(apparatus.id,
                apparatusName: apparatus.name),
          ),
        RoleNavigationDrawerDestination(
          icon: Icons.menu_book_outlined,
          selectedIcon: Icons.menu_book_rounded,
          label: l10n.productionText('worker.instructions'),
          routeName: AppRoutes.apparatusWorkInstructions,
        ),
        if (RouteAccess.canOpen(AppRoutes.inventoryMovements))
          RoleNavigationDrawerDestination(
            icon: Icons.swap_horiz_outlined,
            selectedIcon: Icons.swap_horiz_rounded,
            label: l10n.productionText('worker.transfer'),
            routeName: AppRoutes.inventoryMovements,
            push: true,
          ),
        RoleNavigationDrawerDestination(
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          label: l10n.profileTitle,
          routeName: AppRoutes.profile,
        ),
      ],
    );
  }
}
