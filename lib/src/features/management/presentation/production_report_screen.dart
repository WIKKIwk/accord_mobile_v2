import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../production/presentation/widgets/opened_order_list.dart';
import '../../shared/models/app_models.dart';
import '../logic/report_condition.dart';
import 'widgets/management_shell.dart';
import 'widgets/report_filter_sheet.dart';
import 'widgets/report_period_picker.dart';

class ProductionReportScreen extends StatelessWidget {
  const ProductionReportScreen({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: AppSession.instance.revision,
        builder: (_, __, ___) =>
            _OrdersReport(key: ValueKey(currentSessionReadScope())),
      );
}

class _OrdersReport extends StatefulWidget {
  const _OrdersReport({super.key});

  @override
  State<_OrdersReport> createState() => _OrdersReportState();
}

class _OrdersReportState extends State<_OrdersReport> {
  ReportPeriod _period = todayReportPeriod();
  List<ReportCondition> _conditions = [];

  final _scope = currentSessionReadScope();
  final _selected = <String>{};
  final _scroll = ScrollController();
  final _rows = <String, AdminOrderListRow>{};
  final _pending = <String, AdminPendingOrderListRow>{};
  List<AdminApparatus> _catalog = const [];
  AdminProductionOrderPage? _last;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMore);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _loadMore() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 240 &&
        !_loading &&
        !_failed &&
        _last?.nextCursor != null) {
      _load(append: true);
    }
  }

  Future<void> _load({bool append = false}) async {
    if (_loading || _scope != currentSessionReadScope()) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final previous = append ? _last : null;
    try {
      final api = MobileApi.instance;
      final (page, catalog) = await (
        api.adminProductionOrderPage(AdminProductionOrderPageRequest(
            view: 'orders', cursor: previous?.nextCursor)),
        append ? Future.value(_catalog) : api.adminApparatus(limit: 10000),
      ).wait;
      if (!mounted || _scope != currentSessionReadScope()) return;
      if (page == null ||
          !page.isOrdersList ||
          page.offset != (append ? _rows.length + _pending.length : 0) ||
          (previous != null &&
              (previous.version != page.version ||
                  previous.epoch != page.epoch ||
                  previous.scope != page.scope ||
                  [...page.orderIds, ...page.pendingIds].any((id) =>
                      _rows.containsKey(id) || _pending.containsKey(id))))) {
        throw const FormatException('Inconsistent order page');
      }
      if (!append) {
        _rows.clear();
        _pending.clear();
      }
      _catalog = catalog;
      _last = page;
      for (final id in page.orderIds) {
        _rows[id] = page.orderRows[id]!;
      }
      for (final id in page.pendingIds) {
        _pending[id] = page.pendingRows[id]!;
      }
      _selected.retainWhere(
          (id) => _rows.containsKey(id) || _pending.containsKey(id));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMore();
      });
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _format(String format) {
    if (!mounted || _scope != currentSessionReadScope()) return;
    final l10n = context.l10n;
    final target = _selected.isEmpty
        ? l10n.reportText('all')
        : l10n.reportSelected(_selected.length);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text('$format · $target\n${l10n.reportExportUnavailable}')));
  }

  Future<void> _edit() async {
    final scope = currentSessionReadScope();
    final result = await showModalBottomSheet<List<ReportCondition>>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ReportFilterSheet(conditions: _conditions),
    );
    if (!mounted || result == null || scope != currentSessionReadScope()) {
      return;
    }
    setState(() {
      _conditions = result;
      _selected.clear();
    });
  }

  String _summary(ReportCondition condition) {
    final text = context.l10n.reportText;
    return [
      if (condition.family != null) text(condition.family!),
      if (condition.machines.isNotEmpty) condition.machines.values.join(', '),
      if (condition.workers.isNotEmpty) condition.workers.values.join(', '),
      if (condition.statuses.isNotEmpty)
        condition.statuses.map((s) => text(s.name)).join(', '),
    ].join(' · ');
  }

  Widget _filters() {
    final l10n = context.l10n;
    final filter = l10n.reportText('filter');
    return SliverToBoxAdapter(
        child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: ReportPeriodPicker(
                  value: _period,
                  onChanged: (value) => setState(() {
                        _period = value;
                        _selected.clear();
                      }))),
          FilledButton.tonalIcon(
            style: appCompactActionButtonStyle(Theme.of(context).textTheme),
            onPressed: _edit,
            icon: const Icon(Icons.tune_rounded),
            label: Text(_conditions.isEmpty
                ? filter
                : '$filter (${_conditions.length})'),
          ),
        ]),
        for (final condition in _conditions)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: condition == _conditions.first
                ? null
                : Text(l10n.reportText('and')),
            title: Text(_summary(condition)),
            onTap: _edit,
            trailing: IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() {
                _conditions.remove(condition);
                _selected.clear();
              }),
            ),
          ),
      ]),
    ));
  }

  Widget _orderList() => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        sliver: OpenedOrderList(
          asSliver: true,
          orders: [for (final row in _rows.values) row.toPresentationOrder()],
          orderRows: _rows,
          pendingRows: _pending.values.toList(),
          apparatusCatalog: _catalog,
          customerNameByMapId: const {},
          orderStatusesByOrderId: const {},
          orderControlsByOrderId: const {},
          queueStatesByApparatus: const {},
          stageStatesByOrderId: const {},
          queueActionControlsByApparatus: const {},
          visibleOrderIdsByApparatus: const {},
          selectedOrderIds: _selected,
          onInfoOrder:
              _selected.isEmpty ? null : (order) => _toggle(order.map.id),
          onLongPressOrder: (order) => _toggle(order.map.id),
          onPendingRow: _selected.isEmpty ? null : (row) => _toggle(row.id),
          onLongPressPendingRow: (row) => _toggle(row.id),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ManagementShell(
      title: l10n.reportTitle,
      selectedRouteName: AppRoutes.adminReport,
      activeTab: null,
      primaryFabActions: [
        for (final (format, icon) in const [
          ('Excel', Icons.table_chart_outlined),
          ('CSV', Icons.grid_on_rounded),
          ('PDF', Icons.picture_as_pdf_outlined),
        ])
          FabMenuAction(
              title: format, icon: icon, onTap: () => _format(format)),
      ],
      child: DefaultTabController(
        length: 1,
        child: Builder(
            builder: (context) => Column(children: [
                  SurfaceTabBar(
                    controller: DefaultTabController.of(context),
                    tabs: [Tab(text: l10n.adminText('production.orders'))],
                  ),
                  if (_selected.isNotEmpty)
                    Padding(
                      padding:
                          const EdgeInsetsDirectional.only(start: 16, end: 4),
                      child: Row(children: [
                        Expanded(
                            child: Text(l10n.reportSelected(_selected.length))),
                        IconButton(
                          tooltip: l10n.clearTitle,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(_selected.clear),
                        ),
                      ]),
                    ),
                  Expanded(
                      child: Material(
                    type: MaterialType.transparency,
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: CustomScrollView(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          _filters(),
                          if (_rows.isNotEmpty || _pending.isNotEmpty)
                            _orderList(),
                          if (_loading)
                            const SliverToBoxAdapter(
                                child: Center(child: AppLoadingIndicator()))
                          else if (_failed)
                            SliverToBoxAdapter(
                                child: AppRetryState(
                                    message: l10n.reportText('error'),
                                    onRetry: _load))
                          else if (_rows.isEmpty && _pending.isEmpty)
                            SliverToBoxAdapter(
                                child: EmptyOpenedOrders(
                                    message: l10n
                                        .adminText('production.open_empty'))),
                          const SliverToBoxAdapter(
                              child: SizedBox(height: 112)),
                        ],
                      ),
                    ),
                  )),
                ])),
      ),
    );
  }
}
