import 'dart:async';
import '../../../core/realtime/worker_live_connection.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/production/worker_queue_limit_store.dart';
import '../../../core/printing/progress_printer_option.dart';
import '../../../core/search/search_normalizer.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/feedback/worker_corrections.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/transfer/transfer_list.dart';
import '../../aparatchi/presentation/widgets/aparatchi_dock.dart';
import '../../production/presentation/widgets/production_queue_page.dart';
import '../../production/presentation/widgets/production_sequence_row.dart';
import '../../production/presentation/widgets/worker_queue_limit_filter.dart';
import '../../production/presentation/widgets/worker_queue_list.dart';
import '../../shared/presentation/widgets/order_image_thumb.dart';
import '../logic/history_labels.dart';
import '../../preparation/presentation/widgets/preparation_cut_layout.dart';
import '../models/raw_material_split_models.dart';
import 'raw_material_split_navigation.dart';
import 'raw_material_split_result_view.dart';
import 'raw_material_split_print.dart';
import '../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import 'raw_split_cut_plan_card.dart';

class RawSplitWorkerQueue extends StatefulWidget {
  const RawSplitWorkerQueue({
    super.key,
    required this.apparatusLabel,
    required this.snapshot,
    required this.selectedWarehouse,
    required this.onChooseWarehouse,
    required this.busy,
    required this.error,
    required this.onRefresh,
    required this.onOpenRoll,
    required this.printerAction,
    this.selectedPrinter,
    required this.metalayzer,
    required this.onWindow,
    required this.limit,
  });

  final String apparatusLabel;
  final RawSplitSnapshot? snapshot;
  final String? selectedWarehouse;
  final VoidCallback onChooseWarehouse;
  final bool busy;
  final String? error;
  final Future<void> Function() onRefresh;
  final Future<void> Function(RawSplitRoll?) onOpenRoll;
  final Widget printerAction;
  final ProgressPrinterOption? selectedPrinter;
  final bool metalayzer;
  final int limit;
  final void Function(int, String) onWindow;

  @override
  State<RawSplitWorkerQueue> createState() => _RawSplitWorkerQueueState();
}

class _RawSplitWorkerQueueState extends State<RawSplitWorkerQueue>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _account = MobileApi.instance.rawSplitScope();
  final _session = currentSessionReadScope();
  int get _limit => widget.limit;
  Timer? _debounce;
  bool _reactivationInFlight = false;

  bool Function([RawSplitRoll?]) _historyGuard(RawSplitResult result) {
    final scope = widget.snapshot?.scope;
    return ([output]) => mounted &&
        _session == currentSessionReadScope() &&
        _tabs.index == 1 &&
        !widget.metalayzer &&
        widget.snapshot?.scope == scope &&
        widget.snapshot?.history.any((r) =>
            r.id == result.id && r.source.stockId == result.source.stockId &&
            r.apparatus == result.apparatus && r.partial == result.partial &&
            (output == null || r.outputs.any((o) =>
                o.stockId == output.stockId && o.barcode == output.barcode))) == true;
  }

  Future<void> _showReport(RawSplitResult result) {
    final current = _historyGuard(result);
    if (!current()) return Future<void>.value();
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RawSplitDetailsSheet.readOnly(
        result: result,
        onOutput: (sheet, output, hold) {
          bool valid() => sheet.mounted && current(output);
          if (!valid() || _reactivationInFlight) return;
          Future<void> details() => showWorkerOutputQr(
                context: sheet,
                payload: output.barcode,
                canReprint: valid,
                selectedPrinter: widget.selectedPrinter,
                printLabel: (printer) async {
                  await printRawSplitOutput(result.id, output, printer);
                  return null;
                },
                builder: (reprint) => rawSplitOutputQrSheet(result, output, reprint),
              );
          if (hold && !result.partial && result.apparatus?.trim().isNotEmpty == true) {
            unawaited(_showRollActions(result, output: output,
                report: sheet, showDetails: details));
          } else {
            unawaited(details());
          }
        },
      ),
    );
  }

  Future<void> _showRollActions(RawSplitResult result, {
    RawSplitRoll? output,
    BuildContext? report,
    Future<void> Function()? showDetails,
  }) async {
    final apparatus = result.apparatus;
    if (_reactivationInFlight || apparatus == null || result.partial) return;
    final stillListed = _historyGuard(result);
    bool current() => (report == null || report.mounted) && stillListed(output);
    if (!current()) return;
    final roll = output ?? result.source;
    _reactivationInFlight = true;
    try {
      final attempted = await previewWorkerReactivation(
        context: context,
        apparatus: apparatus,
        orderId: result.source.stockId,
        batchId: result.id,
        preparation: true,
        isCurrent: current,
        identityFor: (_) => '${roll.labelName}\n${roll.barcode}',
        action: 'Ishni qayta ochish',
        explanation: 'Oxirgi kesimdagi ${result.outputs.length} ta rulonning QR kodlari bekor qilinadi. '
            'Manba rulon oxirgi kesimdan oldingi vazn va metraj bilan pauzaga qaytadi. '
            'Avval yechilgan rulonlar saqlanadi.',
        showDetails: () {
          _reactivationInFlight = false;
          return showDetails?.call() ?? _showReport(result);
        },
      );
      if (attempted && mounted && _session == currentSessionReadScope()) {
        if (report != null && report.mounted && ModalRoute.isCurrentOf(report) == true) {
          Navigator.of(report).pop();
        }
        await widget.onRefresh();
      }
    } finally {
      _reactivationInFlight = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tabs.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _openRoll([RawSplitRoll? roll]) async {
    _focus.unfocus();
    await widget.onOpenRoll(roll);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final snapshot = widget.snapshot;
    final metal = widget.metalayzer;
    final queue = snapshot?.queue;
    final history = snapshot?.history ?? const <RawSplitResult>[];
    final limitFilter = WorkerQueueLimitFilter(
      limit: _limit,
      onChanged: (value) {
        widget.onWindow(value, _search.text);
        WorkerQueueLimitStore.save(_account, value);
      },
    );
    return ProductionQueuePage(
      searchController: _search,
      searchFocus: _focus,
      onSearch: (value) {
        setState(() {});
        _debounce?.cancel();
        _debounce = workerQueueSearch(value, (text) => widget.onWindow(_limit, text));
      },
      hintText: 'Rulon yoki buyurtma qidirish',
      drawer: RawMaterialSplitDrawer(metalayzer: metal),
      loading: widget.busy,
      actions: [if (!metal) widget.printerAction],
      bottom: AparatchiDock(
        activeTab: AparatchiDockTab.home,
        homeRoute: AppRoutes.preparationWorkerQueue,
        primaryActions: [
          FabMenuAction(
            title: l10n.productionText('worker.action.scan'),
            icon: Icons.qr_code_scanner_rounded,
            onTap: _openRoll,
          ),
          FabMenuAction(
            title: 'Ombor tanlash',
            icon: Icons.warehouse_outlined,
            enabled: !widget.busy && snapshot != null,
            onTap: widget.onChooseWarehouse,
          ),
          if (!metal) FabMenuAction(
            title: l10n.productionText('worker.daily'),
            icon: Icons.today_rounded,
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.preparationWorkerDaily),
          ),
          if (!metal) FabMenuAction(
            title: 'Rezka tarixi',
            icon: Icons.history_rounded,
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.rawMaterialSplitHistory),
          ),
        ],
      ),
      child: Column(
        children: [
          if (widget.error case final message?)
            ListTile(
              title: Text(message),
              trailing: TextButton(
                onPressed: widget.busy ? null : widget.onRefresh,
                child: const Text('Qayta urinish'),
              ),
            ),
          if (metal) limitFilter,
          Expanded(
            child: WorkerQueueTabs(
              controller: _tabs,
              isScrollable: metal,
              belowTabBar: metal ? null : limitFilter,
              labels: [
                widget.apparatusLabel,
                l10n.productionText('worker.queue.tab.completed')
              ],
              children: [
                _list(
                  [
                    for (final roll in queue ?? const <RawSplitRoll>[])
                      (roll, null)
                  ],
                  completed: false,
                  heading: l10n.productionText('worker.queue.your.apparatus'),
                  empty: queue == null
                      ? 'Navbat olinmadi. QR kodni skanerlang.'
                      : 'Navbatda rulon yo‘q.',
                ),
                _list(
                  [
                    for (final result in history) if (!result.partial) (result.source, result),
                    for (final roll in snapshot?.metalayzerHistory ?? const <RawSplitRoll>[]) (roll, null),
                  ],
                  completed: true,
                  empty: metal ? 'Hali metallangan rulon yo‘q.' : 'Hali bo‘lish tarixi yo‘q.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    List<(RawSplitRoll, RawSplitResult?)> rows, {
    required bool completed,
    required String empty,
    String? heading,
  }) {
    final warehouse = widget.selectedWarehouse?.toLowerCase();
    final scoped = warehouse == null
        ? rows
        : rows.where((row) => row.$1.warehouse.toLowerCase() == warehouse);
    final matches = scoped.indexed.where((entry) {
      final (roll, result) = entry.$2;
      return searchMatches(_search.text, [
        roll.barcode,
        roll.labelName,
        roll.itemCode,
        roll.warehouse,
        for (final lane in roll.lanes) lane.code,
        if (result != null)
          for (final output in result.outputs) output.barcode,
      ]);
    });
    final visible = _limit == WorkerQueueLimitStore.allLimit
        ? matches
        : matches.take(_limit);
    return AppRefreshIndicator(
      onRefresh: widget.onRefresh,
      allowRefreshOnShortContent: true,
      child: WorkerQueueList(
        scrollKey: PageStorageKey('split-queue-$completed'),
        items: visible.toList(growable: false),
        physics: const TopRefreshScrollPhysics(),
        itemId: (entry) => entry.$2.$1.stockId,
        heading: heading,
        bottomPadding: MediaQuery.viewPaddingOf(context).bottom + 136,
        emptyMessage: widget.snapshot == null
            ? ''
            : _search.text.trim().isEmpty
                ? empty
                : 'Qidiruvga mos rulon topilmadi.',
        rowBuilder: (context, entry, _, slot) {
          final (index, (roll, result)) = entry;
          return RawSplitSequenceRow(
            slot: slot,
            index: index,
            roll: roll,
            result: result,
            onTap: result == null
                ? () => _openRoll(roll)
                : () => _showReport(result),
            onLongPress: completed && result != null && !result.partial &&
                    result.apparatus?.trim().isNotEmpty == true && !widget.metalayzer
                ? () => _showRollActions(result)
                : null,
          );
        },
      ),
    );
  }
}

class RawSplitSequenceRow extends StatelessWidget {
  const RawSplitSequenceRow({
    super.key,
    required this.slot,
    required this.index,
    required this.roll,
    this.result,
    this.onTap,
    this.onLongPress,
    this.dragHandle,
  });

  final M3SegmentVerticalSlot slot;
  final int index;
  final RawSplitRoll roll;
  final RawSplitResult? result;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    final theme = Theme.of(context);
    final id = 'split-${roll.stockId}';
    final hasHadavoy = roll.lanes.any((lane) => lane.hadavoy) ||
        (result?.outputs.any((o) => o.lanes.any((lane) => lane.hadavoy)) ?? false);
    return ProductionSequenceRow(
      dragHandle: dragHandle,
      identity: id,
      slot: slot,
      index: index,
      cover: OrderCoverImage(
        displayName: roll.itemName,
        heroTag: 'production-order-cover-$id',
      ),
      title: TransferItemTitle(
        code: '',
        title: roll.labelName,
        titleColor: hasHadavoy ? theme.hadavoyText : null,
        identity: id,
        theme: theme,
        scheme: theme.colorScheme,
      ),
      subtitle: [
        if (hasHadavoy && !roll.isHadavoy) 'Hadavoy',
        if (result == null && roll.startedAt != null)
          roll.paused ? 'Rulon yechilgan' : 'Ishda',
        if (result == null && roll.overruns.isNotEmpty) 'Astatka',
        roll.barcode,
        if (roll.material case final material?)
          formatQuantityWithUnit(material.qty, material.uom,
              decimalPlaces: 6, trimTrailingZeros: true)
        else if (result == null)
          '${rawSplitDisplay(roll.kg)} kg'
        else
          rawSplitSubtitle(result),
        if (roll.lanes.isNotEmpty) rawSplitLaneSummary(roll.lanes),
      ].join(' · '),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
