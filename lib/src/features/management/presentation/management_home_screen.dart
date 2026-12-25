import 'package:flutter/widgets.dart';

import '../../../app/access/route_access.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/notifications/hub/refresh_hub.dart';
import '../../../core/session/session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../../core/widgets/shell/app_shell.dart' show AppRefreshIndicator;
import 'widgets/management_dock.dart';
import 'widgets/management_shell.dart';
import '../state/management_overview_store.dart';
import '../../shared/models/app_models.dart';
import '../logic/management_home_access.dart';
import 'widgets/home_menu.dart';

class ManagementHomeScreen extends StatefulWidget {
  const ManagementHomeScreen({super.key});

  @override
  State<ManagementHomeScreen> createState() => _ManagementHomeScreenState();
}

class _ManagementHomeScreenState extends State<ManagementHomeScreen> {
  // The Qadoq menu contains static shortcuts, no supplier totals.
  final _qadoq = AppSession.instance.inQadoq;
  int _refreshVersion = 0;
  bool _openingRoute = false;

  @override
  void initState() {
    super.initState();
    if (_qadoq) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _access.canLoadSummary) {
        ManagementOverviewStore.instance.bootstrapSummary();
      }
    });
    RefreshHub.instance.addListener(_handlePushRefresh);
  }

  @override
  void dispose() {
    RefreshHub.instance.removeListener(_handlePushRefresh);
    super.dispose();
  }

  void _handlePushRefresh() {
    if (!mounted || RefreshHub.instance.topic != 'admin') {
      return;
    }
    if (_refreshVersion == RefreshHub.instance.version) {
      return;
    }
    _refreshVersion = RefreshHub.instance.version;
    _reload();
  }

  Future<void> _reload() async {
    if (!_qadoq && _access.canLoadSummary) {
      await ManagementOverviewStore.instance.refreshSummary();
    }
  }

  ManagementHomeAccess get _access => ManagementHomeAccess(
        role: AppSession.instance.workspaceProfile?.role,
        hasCapability: AppSession.instance.can,
        canOpenRoute: RouteAccess.canOpen,
      );

  Future<void> _openAndReload(String routeName) async {
    if (_openingRoute) {
      return;
    }
    _openingRoute = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) {
        return;
      }
      await Navigator.of(context).pushNamed(routeName);
      if (!mounted) {
        return;
      }
      await _reload();
    } finally {
      _openingRoute = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    return ManagementShell(
      title: _qadoq
          ? 'Qadoq'
          : AppSession.instance.workspaceProfile?.role == UserRole.brigader
              ? userRoleLabel(UserRole.brigader)
              : AppSession.instance.workspaceProfile?.role ==
                      UserRole.salesManager
                  ? userRoleLabel(UserRole.salesManager)
                  : context.l10n.adminRoleName,
      selectedRouteName: AppSession.instance.homeRoute,
      activeTab: ManagementDockTab.home,
      bottomDockFadeStrength: null,
      child: ColoredBox(
        color: AppTheme.shellStart(context),
        child: AnimatedBuilder(
          animation: ManagementOverviewStore.instance,
          builder: (context, _) {
            final store = ManagementOverviewStore.instance;
            final access = _access;
            final canLoadSummary = !_qadoq && access.canLoadSummary;
            if (canLoadSummary &&
                store.loadingSummary &&
                !store.loadedSummary) {
              return const Center(child: AppLoadingIndicator());
            }
            if (canLoadSummary &&
                store.summaryError != null &&
                !store.loadedSummary) {
              return AppRetryState(onRetry: _reload);
            }

            final menu = ListView(
              physics: const TopRefreshScrollPhysics(),
              padding: EdgeInsets.only(bottom: bottomPadding),
              children: [
                const SizedBox(height: kHomeMenuInset),
                if (_qadoq || canLoadSummary)
                  HomeShortcutList(access: access, onOpenRoute: _openAndReload)
                else
                  HomeActionList(access: access, onOpenRoute: _openAndReload),
              ],
            );
            if (_qadoq) return menu;
            return AppRefreshIndicator(
              onRefresh: _reload,
              allowRefreshOnShortContent: true,
              child: menu,
            );
          },
        ),
      ),
    );
  }
}
