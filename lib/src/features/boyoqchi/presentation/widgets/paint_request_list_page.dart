import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/feedback/action_message.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../models/returned_paint_models.dart';
import 'boyoqchi_dock.dart';
import 'boyoqchi_navigation_drawer.dart';
import 'paint_request_card.dart';

class PaintRequestListPage extends StatefulWidget {
  const PaintRequestListPage({
    super.key,
    required this.title,
    required this.routeName,
    required this.activeTab,
    required this.load,
    required this.errorTitle,
    required this.emptyTitle,
    required this.emptyIcon,
    required this.detailsBuilder,
  });

  final String title;
  final String routeName;
  final BoyoqchiDockTab activeTab;
  final Future<ReturnedPaintRequestPage> Function() load;
  final String errorTitle;
  final String emptyTitle;
  final IconData emptyIcon;
  final Widget Function(ReturnedPaintRequest, RefreshCallback) detailsBuilder;

  @override
  State<PaintRequestListPage> createState() => _PaintRequestListPageState();
}

class _PaintRequestListPageState extends State<PaintRequestListPage> {
  late Future<ReturnedPaintRequestPage> _requests;
  String? _expandedRequestKey;

  @override
  void initState() {
    super.initState();
    _requests = widget.load();
  }

  Future<void> _refresh() async {
    final requests = widget.load();
    setState(() {
      _requests = requests;
      _expandedRequestKey = null;
    });
    await requests;
  }

  String _requestKey(ReturnedPaintRequest request) {
    final id = request.id.trim();
    if (id.isNotEmpty) return id;
    return '${request.orderId.trim()}|${request.orderCode.trim()}|${request.createdAt.toIso8601String()}';
  }

  void _onRequestExpanded(ReturnedPaintRequest request, bool expanded) {
    setState(() {
      _expandedRequestKey = expanded ? _requestKey(request) : null;
    });
  }

  void _openDrawerRoute(String route) {
    if (ModalRoute.of(context)?.settings.name == route) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 128.0;
    return AppShell(
      title: widget.title,
      subtitle: '',
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      preferNativeTitle: true,
      contentPadding: EdgeInsets.zero,
      drawer: BoyoqchiNavigationDrawer(
        selectedRouteName: widget.routeName,
        onNavigate: _openDrawerRoute,
      ),
      bottom: BoyoqchiDock(activeTab: widget.activeTab),
      child: FutureBuilder<ReturnedPaintRequestPage>(
        future: _requests,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: AppLoadingIndicator());
          }
          if (snapshot.hasError) {
            return ActionMessage(
              icon: Icons.cloud_off_rounded,
              title: widget.errorTitle,
              actionLabel: 'Qayta yuklash',
              onAction: _refresh,
            );
          }
          final requests = snapshot.data?.items ?? const [];
          if (requests.isEmpty) {
            return ActionMessage(
              icon: widget.emptyIcon,
              title: widget.emptyTitle,
              actionLabel: 'Yangilash',
              onAction: _refresh,
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              physics: const TopRefreshScrollPhysics(),
              padding: EdgeInsets.fromLTRB(8, 8, 8, bottomPadding),
              itemCount: requests.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: M3SegmentedListGeometry.gap),
              itemBuilder: (context, index) {
                final request = requests[index];
                return PaintRequestCard(
                  request: request,
                  slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                    index,
                    requests.length,
                  ),
                  expanded: _expandedRequestKey == _requestKey(request),
                  onExpandedChanged: (expanded) =>
                      _onRequestExpanded(request, expanded),
                  details: widget.detailsBuilder(request, _refresh),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
