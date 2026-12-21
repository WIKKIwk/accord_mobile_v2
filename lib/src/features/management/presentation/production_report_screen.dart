import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle, Uint8List;
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/feedback/dialog_title_row.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/navigation/surface_tab_bar.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_retry_state.dart';
import '../../production/presentation/orders/production_orders_screen.dart';
import '../../shared/models/app_models.dart';
import '../logic/report_condition.dart';
import '../logic/report_data.dart';
import '../logic/report_export.dart';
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
  Set<String>? _matchingIds;
  bool _loading = false;
  bool _failed = false;
  bool _exporting = false;
  int _revision = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<ReportData> _data(ReportPeriod period,
      List<ReportCondition> conditions, Set<String> selection) async {
    final api = MobileApi.instance;
    final (raw, catalog) = await (
      api.productionReport(period.dates.start, period.dates.end),
      api.adminApparatus(limit: 10000),
    ).wait;
    return ReportData(raw, conditions, catalog, selection);
  }

  Future<void> _loadFilter() async {
    if (!mounted || _scope != currentSessionReadScope()) return;
    final revision = ++_revision;
    if (_conditions.isEmpty && _period.kind == ReportPeriodKind.today) {
      setState(() {
        _matchingIds = null;
        _loading = _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final report = await _data(_period, List.of(_conditions), {});
      if (!mounted ||
          revision != _revision ||
          _scope != currentSessionReadScope()) {
        return;
      }
      setState(() {
        _matchingIds = report.orders.keys.toSet();
        _selected.retainAll(_matchingIds!);
        _loading = false;
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _filtersChanged() {
    _selected.clear();
    _matchingIds = {};
    _loadFilter();
  }

  Future<void> _format(String format) async {
    if (!mounted || _exporting || _scope != currentSessionReadScope()) return;
    final l10n = context.l10n;
    final target = _selected.isEmpty
        ? l10n.reportText('all')
        : l10n.reportSelected(_selected.length);
    final title = '$format · $target';
    final selection = Set<String>.of(_selected);
    final conditions = _conditions.map(ReportCondition.copy).toList();
    final dates = _period.dates;
    final revision = _revision;
    String day(DateTime d) => d.toIso8601String().split('T').first;
    final period = day(dates.start) == day(dates.end)
        ? day(dates.start)
        : '${day(dates.start)} – ${day(dates.end)}';
    final filters = [
      target,
      ...conditions
          .map((c) => _summary(c, includeWorkers: false))
          .where((s) => s.isNotEmpty)
    ].join(' / ');
    bool active() =>
        mounted && revision == _revision && _scope == currentSessionReadScope();
    void message(String key) {
      if (!active()) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text('$title\n${l10n.reportText(key)}')));
    }

    setState(() => _exporting = true);
    try {
      final report = await _data(_period, conditions, selection);
      if (!active()) return;
      if (report.empty) {
        message('noData');
        return;
      }
      final assets = <Uint8List>[];
      if (format == 'PDF') {
        for (final path in const [
          'assets/fonts/google_sans/GoogleSans-Regular.ttf',
          'assets/fonts/google_sans/GoogleSans-Bold.ttf',
          'assets/fonts/noto_naskh_arabic/NotoNaskhArabic.ttf',
          'assets/branding/accord_pdf_wordmark.png'
        ]) {
          final asset = await rootBundle.load(path);
          assets.add(asset.buffer
              .asUint8List(asset.offsetInBytes, asset.lengthInBytes));
        }
      }
      if (!active()) return;
      final files = await compute(_makeFiles,
          ReportExport(report, format, period, filters, assets: assets));
      if (!mounted || !active()) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
              title: DialogTitleRow(
                  title: title,
                  onClose: () => Navigator.pop(ctx),
                  closeTooltip: l10n.closeAction),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(period),
                    for (final (i, f) in files.indexed)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(i == 0
                              ? Icons.description_outlined
                              : Icons.folder_zip_outlined),
                          title: Text(report.single
                              ? report.workers.values.single
                              : l10n.reportText(
                                  i == 0 ? 'general' : 'workersZip')),
                          subtitle: Text(
                              '${f.filename.split('.').last.toUpperCase()} · ${(f.bytes.length / 1024).toStringAsFixed(1)} KB'),
                          trailing: const Icon(Icons.download_rounded),
                          onTap: () async {
                            if (!active()) return;
                            try {
                              await FilePicker.platform.saveFile(
                                  fileName: f.filename,
                                  bytes: Uint8List.fromList(f.bytes));
                            } catch (_) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              message('saveError');
                            }
                          })
                  ])));
    } catch (_) {
      message('exportError');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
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
      _filtersChanged();
    });
  }

  String _summary(ReportCondition condition, {bool includeWorkers = true}) {
    final text = context.l10n.reportText;
    return [
      if (condition.family != null) text(condition.family!),
      if (condition.machines.isNotEmpty) condition.machines.values.join(', '),
      if (includeWorkers && condition.workers.isNotEmpty)
        condition.workers.values.join(', '),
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
                        _filtersChanged();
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
        if (_loading) const AppLoadingIndicator(),
        if (_failed)
          AppRetryState(
              message: l10n.reportText('error'), onRetry: _loadFilter),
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
                _filtersChanged();
              }),
            ),
          ),
      ]),
    ));
  }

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
                  Stack(children: [
                    SurfaceTabBar(
                      controller: DefaultTabController.of(context),
                      tabs: [
                        Tab(
                            text: _selected.isEmpty
                                ? l10n.adminText('production.orders')
                                : l10n.reportSelected(_selected.length))
                      ],
                    ),
                    if (_selected.isNotEmpty)
                      PositionedDirectional(
                          end: 4,
                          top: 0,
                          bottom: 0,
                          child: IconButton(
                            tooltip: l10n.clearTitle,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(_selected.clear),
                          )),
                  ]),
                  if (_exporting)
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const AppLoadingIndicator(),
                      Flexible(child: Text(l10n.reportText('preparing')))
                    ]),
                  Expanded(
                      child: Material(
                    type: MaterialType.transparency,
                    child: ProductionOrdersScreen(report: (
                      filterSliver: _filters(),
                      matchingIds: _matchingIds,
                      selectedIds: _selected,
                      toggle: _toggle,
                      refresh: _loadFilter,
                      scroll: _scroll,
                    )),
                  )),
                ])),
      ),
    );
  }
}

Future<List<DownloadedFile>> _makeFiles(ReportExport request) =>
    request.create();
