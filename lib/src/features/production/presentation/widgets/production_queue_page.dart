import 'package:material_ui/material_ui.dart';

import '../../../../core/session/state/app_session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/forms/app_search_field.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import 'production_orders_tab_bar.dart';

class ProductionQueuePage extends StatelessWidget {
  const ProductionQueuePage({
    super.key,
    required this.drawer,
    required this.bottom,
    required this.searchController,
    required this.searchFocus,
    required this.onSearch,
    required this.hintText,
    required this.child,
    this.title = '',
    this.showMenu = true,
    this.backFallbackRoute,
    this.actions = const [],
    this.loading = false,
  });

  final Widget? drawer, bottom;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final ValueChanged<String> onSearch;
  final String hintText, title;
  final bool showMenu, loading;
  final String? backFallbackRoute;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppShell(
        drawer: drawer,
        title: title,
        subtitle: '',
        nativeTopBar: true,
        actions: actions,
        appBarBottomLoading: loading,
        automaticallyImplyNativeLeading: backFallbackRoute != null,
        backFallbackRoute: backFallbackRoute,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        profileActionListenable: searchFocus,
        showProfileActionResolver: () => !searchFocus.hasFocus,
        titleWidget: AppSearchField(
          showLeading: backFallbackRoute == null,
          controller: searchController,
          focusNode: searchFocus,
          hintText: hintText,
          onChanged: onSearch,
          onClear: () {
            searchController.clear();
            onSearch('');
          },
          fallbackRoute: showMenu ? null : AppSession.instance.homeRoute,
          onBackWithContext: showMenu
              ? (context) => AppShellDrawerScope.maybeOf(context)?.openDrawer()
              : null,
          leadingIcon: showMenu ? Icons.menu_rounded : Icons.arrow_back_rounded,
          leadingTooltip: showMenu
              ? MaterialLocalizations.of(context).openAppDrawerTooltip
              : null,
        ),
        bottom: bottom,
        bottomDockFadeStrength: null,
        contentPadding: EdgeInsets.zero,
        child: child,
      );
}

class WorkerQueueTabs extends StatelessWidget {
  const WorkerQueueTabs({
    super.key,
    required this.controller,
    required this.labels,
    required this.children,
    this.isScrollable = true,
    this.belowTabBar,
  });

  final TabController controller;
  final List<String> labels;
  final List<Widget> children;
  final bool isScrollable;
  final Widget? belowTabBar;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProductionOrdersTabBar(
            controller: controller,
            labels: labels,
            isScrollable: isScrollable,
          ),
          if (belowTabBar != null) belowTabBar!,
          Expanded(
              child: TabBarView(controller: controller, children: children)),
        ],
      );
}
