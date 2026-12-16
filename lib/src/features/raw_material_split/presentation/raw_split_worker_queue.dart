import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/production/worker_queue_limit_store.dart';
import '../../../core/scanner/raw_material_barcode.dart';
import '../../../core/search/search_normalizer.dart';
import '../../../core/widgets/display/app_info_row.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/navigation/fab_action_menu.dart';
import '../../../core/widgets/scanner/production_quick_scanner_panel.dart';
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
import '../models/raw_material_split_models.dart';
import 'raw_material_split_navigation.dart';
import 'raw_material_split_result_view.dart';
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
    required this.onScan,
    required this.onRollScanned,
    required this.printerAction,
  });

  final String apparatusLabel;
  final RawSplitSnapshot? snapshot;
  final String? selectedWarehouse;
  final VoidCallback onChooseWarehouse;
  final bool busy;
  final String? error;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onScan;
  final Future<void> Function(RawSplitRoll) onRollScanned;
  final Widget printerAction;

  @override
  State<RawSplitWorkerQueue> createState() => _RawSplitWorkerQueueState();
}

class _RawSplitWorkerQueueState extends State<RawSplitWorkerQueue>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _account = MobileApi.instance.rawSplitScope();
  int _limit = WorkerQueueLimitStore.defaultLimit;

  @override
  void initState() {
    super.initState();
    WorkerQueueLimitStore.load(_account).then((limit) {
      if (mounted) setState(() => _limit = limit);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    _focus.unfocus();
    await widget.onScan();
  }

  Future<void> _showRoll(RawSplitRoll roll) async {
    _focus.unfocus();
    late final source = MobileApi.instance.rawSplitSource(roll.barcode);
    var rejected = false;
    var scanned = false;
    final scan = await showWorkerOrderDetailSheet<bool>(
      context: context,
      builder: (context) => FutureBuilder<RawSplitRoll>(
        future: source,
        builder: (context, snapshot) {
          final loaded = snapshot.data;
          final changed = loaded != null &&
              (loaded.stockId != roll.stockId ||
                  loaded.barcode.toLowerCase() != roll.barcode.toLowerCase());
          final current = changed ? roll : loaded ?? roll;
          final guide = loaded?.guide;
          final cut = guide?.ready == true ? guide?.cut : null;
          final length = current.lengthM?.trim() ?? '';
          return WorkerOrderDetailList(
            respectKeyboard: true,
            children: [
              WorkerOrderDetailHeader(
                title: current.labelName,
                subtitle: current.barcode,
              ),
              if (!changed && cut != null) ...[
                StatefulBuilder(
                  builder: (context, setScannerState) => ProductionQuickScannerPanel(
                    statusText: rejected
                        ? 'QR kod tanlangan rulonga mos emas.'
                        : context.l10n.productionText('worker.material.scanner.title'),
                    feedback: rejected ? ProductionQuickScanFeedback.rejected : null,
                    onCodeDetected: (rawValue) async {
                      if (scanned || !context.mounted ||
                          ModalRoute.of(context)?.isCurrent != true) {
                        return;
                      }
                      final barcode = rawMaterialBarcodeFromQr(rawValue);
                      if (barcode.toLowerCase() != roll.barcode.toLowerCase()) {
                        setScannerState(() => rejected = true);
                        return;
                      }
                      scanned = true;
                      Navigator.of(context).pop(true);
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              WorkerOrderDetailCard(
                child: Column(
                  children: [
                    AppInfoRow(label: 'Ombor', value: current.warehouse),
                    AppInfoRow(
                      label: 'Rulon',
                      value: [
                        '${rawSplitDisplay(current.kg)} kg',
                        if (length.isNotEmpty) '${rawSplitDisplay(length)} m',
                      ].join(' · '),
                    ),
                    if (!changed && cut != null)
                      AppInfoRow(
                        label: 'Kesim',
                        value: '${cut.outputs.expand((o) => o.lanes).length} ta kadr · '
                            '${cut.outputs.length} ta rulon',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (snapshot.connectionState != ConnectionState.done)
                const LinearProgressIndicator()
              else if (changed)
                const Text('Rulon o‘zgargan. Navbatni yangilang.')
              else if (snapshot.error case MobileApiException(:final message))
                Text(message)
              else if (cut == null)
                Text(guide?.message ?? 'Kesim rejasi olinmadi. Qayta urinib ko‘ring.')
              else ...[
                RawSplitCutPlanCard(cut: cut, apparatusName: guide?.apparatusName),
                const SizedBox(height: 8),
                WorkerOrderDetailCard(
                  child: Column(
                    children: [
                      for (final (i, output) in cut.outputs.indexed)
                        AppInfoRow(
                          label: '${i + 1}-rulon · ${rawSplitDisplay(output.width)} mm',
                          value: rawSplitLaneSummary(output.lanes),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
    if (mounted && scan == true) await widget.onRollScanned(roll);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final snapshot = widget.snapshot;
    final queue = snapshot?.queue;
    final history = snapshot?.history ?? const <RawSplitResult>[];
    return ProductionQueuePage(
      searchController: _search,
      searchFocus: _focus,
      onSearch: (_) => setState(() {}),
      hintText: 'Rulon yoki buyurtma qidirish',
      drawer: const RawMaterialSplitDrawer(),
      loading: widget.busy,
      actions: [widget.printerAction],
      bottom: AparatchiDock(
        activeTab: AparatchiDockTab.home,
        homeRoute: AppRoutes.preparationWorkerQueue,
        primaryActions: [
          FabMenuAction(
            title: l10n.productionText('worker.action.scan'),
            icon: Icons.qr_code_scanner_rounded,
            onTap: _scan,
          ),
          FabMenuAction(
            title: 'Ombor tanlash',
            icon: Icons.warehouse_outlined,
            enabled: !widget.busy && snapshot != null,
            onTap: widget.onChooseWarehouse,
          ),
          FabMenuAction(
            title: l10n.productionText('worker.daily'),
            icon: Icons.today_rounded,
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.preparationWorkerDaily),
          ),
          FabMenuAction(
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
          WorkerQueueLimitFilter(
            limit: _limit,
            onChanged: (value) {
              setState(() => _limit = value);
              WorkerQueueLimitStore.save(_account, value);
            },
          ),
          Expanded(
            child: WorkerQueueTabs(
              controller: _tabs,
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
                  [for (final result in history) (result.source, result)],
                  completed: true,
                  empty: 'Hali bo‘lish tarixi yo‘q.',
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
          final theme = Theme.of(context);
          final id = 'split-${roll.stockId}';
          return ProductionSequenceRow(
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
              identity: id,
              theme: theme,
              scheme: theme.colorScheme,
            ),
            subtitle: [
              roll.barcode,
              if (result == null)
                '${rawSplitDisplay(roll.kg)} kg'
              else
                rawSplitSubtitle(result),
              if (roll.lanes.isNotEmpty) rawSplitLaneSummary(roll.lanes),
            ].join(' · '),
            onTap: result == null
                ? () => _showRoll(roll)
                : () => showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) =>
                          RawSplitDetailsSheet.readOnly(result: result),
                    ),
          );
        },
      ),
    );
  }
}
