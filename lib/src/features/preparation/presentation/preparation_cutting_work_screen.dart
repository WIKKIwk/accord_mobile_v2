import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/production/worker_queue_limit_store.dart';
import '../../../core/search/search_normalizer.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/transfer/transfer_list.dart';
import '../../shared/presentation/widgets/order_image_thumb.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../production/presentation/widgets/production_orders_tab_bar.dart';
import '../../production/presentation/widgets/production_sequence_row.dart';
import '../../production/presentation/widgets/worker_queue_limit_filter.dart';
import '../../production/presentation/widgets/worker_queue_list.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_history_sheet.dart';
import 'preparation_cutting_job_sheet.dart';
import 'preparation_cutting_live.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_cutting_order_summary.dart';

class PreparationCuttingWorkScreen extends StatefulWidget {
  const PreparationCuttingWorkScreen({super.key, this.daily = false});

  final bool daily;

  @override
  State<PreparationCuttingWorkScreen> createState() =>
      _PreparationCuttingWorkScreenState();
}

class _PreparationCuttingWorkScreenState
    extends State<PreparationCuttingWorkScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _scope = currentSessionReadScope();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final _accountKey = jsonEncode([
    MobileApi.baseUrl,
    AppSession.instance.profile?.role.name,
    AppSession.instance.profile?.ref,
  ]);
  String get _warehouseKey => 'preparation_cutting_warehouse_v1:$_accountKey';
  String? _preferredWarehouseId;
  List<PreparationCuttingWarehouse> _warehouses = const [];
  bool _choosingWarehouse = false;

  PreparationCuttingWarehouse? get _activeWarehouse =>
      _warehouses.where((row) => row.id == _preferredWarehouseId).firstOrNull ??
      (_warehouses.length == 1 ? _warehouses.single : null);

  int _queueLimit = WorkerQueueLimitStore.defaultLimit;
  List<PreparationCuttingJob> _jobs = const [];
  List<PreparationCuttingJob>? _historyJobs;
  TabController? _tabs;
  bool _showHistory = false;
  final _activeQueue = ValueNotifier<List<PreparationCuttingJob>>(const []);
  late final _live = PreparationCuttingLive(
    active: () => _current && _foreground && !widget.daily,
    onMap: _applyLiveQueue,
    onDenied: () => unawaited(_read()),
  );
  int _liveUpdates = 0;
  Timer? _searchDebounce;
  bool _foreground = true;
  bool _loading = true;
  bool _openingSheet = false;
  int _generation = 0;
  int _readsInFlight = 0;
  int _historyRequest = 0;
  bool _readingHistory = false;
  String? _historyError;
  String? _date;
  String? _requestedDate;
  String? _error;

  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.daily) {
      _tabs = TabController(length: 2, vsync: this)..addListener(_tabChanged);
      unawaited(_loadLimit());
      unawaited(_loadWarehouse());
      _live.start();
    }
    unawaited(_read());
  }

  @override
  void dispose() {
    _live.stop();
    _activeQueue.dispose();
    _searchDebounce?.cancel();
    _tabs?.dispose();
    _search.dispose();
    _searchFocus.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadLimit() async {
    try {
      final saved = await WorkerQueueLimitStore.load(_accountKey);
      if (!_current || _queueLimit == saved) return;
      setState(() => _queueLimit = saved);
      if (_showHistory) unawaited(_readHistory());
    } catch (_) {
      // Keep the standard default when device preferences are unavailable.
    }
  }

  Future<void> _loadWarehouse() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_current && _preferredWarehouseId == null) {
        setState(() => _preferredWarehouseId = prefs.getString(_warehouseKey));
      }
    } catch (_) {
      // The worker can choose again if their device preferences are unavailable.
    }
  }

  Future<void> _chooseWarehouse() async {
    if (!_current || _choosingWarehouse) return;
    setState(() => _choosingWarehouse = true);
    try {
      await _read();
      if (!mounted || !_current || _error != null) return;
      final warehouses = _warehouses;
      if (warehouses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tayyorlov masteriga ombor biriktirilmagan.'),
        ));
        return;
      }
      final selected = _activeWarehouse?.id;
      final warehouse = await showModalBottomSheet<PreparationCuttingWarehouse>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (sheetContext) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Tayyor rulonlar ombori')),
              for (final row in warehouses)
                ListTile(
                  leading: const Icon(Icons.warehouse_outlined),
                  title: Text(row.name),
                  selected: row.id == selected,
                  trailing: row.id == selected ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(sheetContext).pop(row),
                ),
            ],
          ),
        ),
      );
      if (!_current || warehouse == null) return;
      final prefs = await SharedPreferences.getInstance();
      if (!_current) return;
      if (!await prefs.setString(_warehouseKey, warehouse.id)) {
        throw StateError('warehouse_preference_save_failed');
      }
      if (_current) setState(() => _preferredWarehouseId = warehouse.id);
    } catch (_) {
      if (mounted && _current) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Ombor tanlovi saqlanmadi. Qayta urinib ko‘ring.'),
        ));
      }
    } finally {
      if (_current) setState(() => _choosingWarehouse = false);
    }
  }

  Widget _warehouseAction() {
    final active = _activeWarehouse;
    final primary = Theme.of(context).colorScheme.primary;
    return IconButton(
      key: const ValueKey('preparation-active-warehouse'),
      tooltip: active == null ? 'Ombor tanlash' : 'Ombor: ${active.name}',
      onPressed: !_current || _choosingWarehouse ? null : _chooseWarehouse,
      color: active == null ? null : primary,
      icon: Badge(
        isLabelVisible: active != null,
        backgroundColor: primary,
        child: const Icon(Icons.warehouse_outlined, size: 22),
      ),
    );
  }

  void _changeLimit(int value) {
    setState(() => _queueLimit = value);
    if (_showHistory) unawaited(_readHistory());
    unawaited(WorkerQueueLimitStore.save(_accountKey, value)
        .catchError((Object _) {}));
  }

  void _tabChanged() {
    final showHistory = _tabs!.index == 1;
    if (!_current || _showHistory == showHistory) return;
    _searchDebounce?.cancel();
    _showHistory = showHistory;
    unawaited(_refresh());
  }

  void _searchChanged() {
    _historyRequest++;
    _readingHistory = false;
    _searchDebounce?.cancel();
    setState(() {
      _historyJobs = null;
      _historyError = null;
    });
    if (_showHistory) {
      _searchDebounce = Timer(const Duration(milliseconds: 250), _readHistory);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _current) {
      _live.start();
      unawaited(_refresh());
    } else {
      _live.stop();
    }
  }

  Future<void> _refresh({bool quiet = false}) =>
      _showHistory ? _readHistory(quiet: quiet) : _read(quiet: quiet);

  Future<void> _readHistory({bool quiet = false}) async {
    if (!_current || (quiet && _readingHistory)) return;
    final request = ++_historyRequest;
    _readingHistory = true;
    try {
      final jobs = await MobileApi.instance.preparationCuttingHistory(
        limit: _queueLimit,
        search: _search.text.trim(),
      );
      if (!_current || request != _historyRequest) return;
      setState(() {
        _historyJobs = jobs;
        _historyError = null;
      });
    } catch (error) {
      if (!_current || request != _historyRequest) return;
      final forbidden = error is MobileApiException && error.statusCode == 403;
      if (quiet && !forbidden && _historyJobs?.isNotEmpty == true) return;
      setState(() {
        if (forbidden) _historyJobs = null;
        _historyError = cuttingWorkError(error);
      });
    } finally {
      if (request == _historyRequest) _readingHistory = false;
    }
  }

  bool _isQueueHead(PreparationCuttingJob job) =>
      preparationCuttingQueueHead(_jobs)?.id == job.id;

  void _applyLiveQueue(PreparationWorkMap map) {
    _liveUpdates++;
    _activeQueue.value = map.jobs;
    setState(() {
      _jobs = map.jobs;
      _loading = false;
      _error = null;
    });
    if (_showHistory) unawaited(_readHistory());
  }

  Future<void> _read({bool quiet = false}) async {
    if (!_current || (quiet && _readsInFlight > 0)) return;
    _readsInFlight++;
    final generation = ++_generation;
    final updates = _liveUpdates;
    try {
      final api = MobileApi.instance;
      final daily = widget.daily
          ? await api.preparationCuttingDaily(date: _requestedDate)
          : null;
      final queue = widget.daily ? null : await api.preparationCuttingQueue();
      if (!_current || generation != _generation) return;
      setState(() {
        if (updates == _liveUpdates) _jobs = daily?.jobs ?? queue!.jobs;
        _warehouses = queue?.warehouses ?? const [];
        _date = daily?.date;
        _error = null;
        _loading = false;
      });
      if (queue != null && updates == _liveUpdates) {
        _activeQueue.value = queue.jobs;
      }
    } catch (error) {
      if (!_current || generation != _generation || updates != _liveUpdates) {
        return;
      }
      final forbidden = error is MobileApiException && error.statusCode == 403;
      if (quiet && !forbidden && _jobs.isNotEmpty && !_loading) return;
      setState(() {
        if (forbidden) {
          _jobs = const [];
          _warehouses = const [];
        }
        _error = forbidden
            ? 'Tayyorlov jamoasi navbati mavjud emas.'
            : cuttingWorkError(error);
        _loading = false;
      });
    } finally {
      _readsInFlight--;
    }
  }

  Future<void> _pickDate() async {
    final tashkent = DateTime.now().toUtc().add(const Duration(hours: 5));
    final today = DateTime(tashkent.year, tashkent.month, tashkent.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date == null ? today : DateTime.parse(_date!),
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked == null || !_current) return;
    setState(() {
      _requestedDate = picked.toIso8601String().split('T').first;
      _loading = true;
      _error = null;
    });
    await _read();
  }

  Future<void> _open(
    PreparationCuttingJob job, {
    required bool head,
    bool showActions = false,
  }) async {
    if (!_current || _openingSheet) return;
    _openingSheet = true;
    _searchFocus.unfocus();
    try {
      var detailJob = job;
      PreparationCuttingAction? initialAction;
      if (showActions) {
        initialAction = await _pickAction(job);
        if (!_current || initialAction == null) return;
        await _read();
        if (!mounted ||
            !_current ||
            ModalRoute.isCurrentOf(context) != true ||
            _error != null) {
          return;
        }
        final latest = _jobs.where((item) => item.id == job.id).firstOrNull;
        if (latest == null ||
            latest.revision != job.revision ||
            !preparationCuttingMenuActions(latest).contains(initialAction)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Bichim holati o‘zgardi. Amalni qayta tanlang.')),
          );
          return;
        }
        detailJob = latest;
      }
      await showWorkerOrderDetailSheet<void>(
        context: context,
        builder: (_) => PreparationCuttingJobSheet(
          job: detailJob,
          canStart: head,
          queue: widget.daily ? null : _activeQueue,
          onChanged: _read,
          initialAction: initialAction,
          warehouse: _activeWarehouse,
        ),
      );
      if (_current && !widget.daily) await _read(quiet: true);
    } finally {
      _openingSheet = false;
    }
  }

  Future<PreparationCuttingAction?> _pickAction(
      PreparationCuttingJob job) async {
    final actions = preparationCuttingMenuActions(job);
    if (actions.isEmpty) return null;
    return showWorkerActionSheet<PreparationCuttingAction>(
      context: context,
      builder: (context) => WorkerActionSheetBody(
        children: [
          Text('Rulon #${job.id}',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(cuttingJobTitle(job)),
          const SizedBox(height: 16),
          for (final action in actions) ...[
            WorkerSheetActionButton(
              icon: action.icon,
              label: context.l10n.productionText(action.labelKey),
              onPressed: () => Navigator.of(context).pop(action),
            ),
            if (action != actions.last) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  PreparationWorkerTab get _tab =>
      widget.daily ? PreparationWorkerTab.daily : PreparationWorkerTab.queue;

  @override
  Widget build(BuildContext context) => AppShell(
        title: widget.daily ? 'Kunlik ish' : 'Bichimlar navbati',
        subtitle: '',
        nativeTopBar: true,
        actions: widget.daily ? null : [_warehouseAction()],
        automaticallyImplyNativeLeading: widget.daily,
        preferDrawerLeading: widget.daily,
        nativeTitleTextStyle:
            widget.daily ? null : AppTheme.nativeAppBarTitleStyle(context),
        profileActionListenable: widget.daily ? null : _searchFocus,
        showProfileActionResolver:
            widget.daily ? null : () => !_searchFocus.hasFocus,
        titleWidget: widget.daily
            ? null
            : AppSearchField(
                controller: _search,
                focusNode: _searchFocus,
                hintText:
                    context.l10n.productionText('worker.queue.search.open'),
                onChanged: (_) => _searchChanged(),
                onClear: () {
                  _search.clear();
                  _searchChanged();
                },
                onBackWithContext: (context) =>
                    AppShellDrawerScope.maybeOf(context)?.openDrawer(),
                leadingIcon: Icons.menu_rounded,
                leadingTooltip:
                    MaterialLocalizations.of(context).openAppDrawerTooltip,
              ),
        contentPadding: widget.daily
            ? const EdgeInsetsDirectional.fromSTEB(4, 0, 6, 0)
            : EdgeInsets.zero,
        drawer: PreparationWorkerDrawer(tab: _tab),
        bottom: PreparationWorkerDock(tab: _tab),
        child: ListenableBuilder(
          listenable: AppSession.instance.revision,
          builder: (context, _) => !_current
              ? const SizedBox.shrink()
              : widget.daily
                  ? _dailyBody()
                  : Column(
                      children: [
                        ProductionOrdersTabBar(
                          controller: _tabs!,
                          labels: const ['Navbat', 'Tugallangan'],
                        ),
                        Expanded(
                          child: TabBarView(
                            controller: _tabs,
                            children: [
                              _queueBody(context, history: false),
                              _queueBody(context, history: true),
                            ],
                          ),
                        ),
                      ],
                    ),
        ),
      );

  Widget _dailyBody() => AppRefreshIndicator(
        onRefresh: _read,
        allowRefreshOnShortContent: true,
        child: CustomScrollView(
          physics: const TopRefreshScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
                child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(_date?.split('-').reversed.join('.') ?? 'Bugun'),
              ),
            )),
            if (_loading || _error != null || _jobs.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: _loading
                      ? const AppLoadingIndicator()
                      : _error != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center),
                                TextButton(
                                  onPressed: () => unawaited(_read()),
                                  child: const Text('Qayta urinish'),
                                ),
                              ],
                            )
                          : const Text('Tanlangan kunda ish tugatilmagan.'),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(6),
                sliver: SliverList.builder(
                  itemCount: _jobs.length,
                  itemBuilder: (_, index) {
                    final job = _jobs[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: M3SegmentFilledSurface(
                        key: ValueKey('preparation-cut-job-${job.id}'),
                        slot:
                            M3SegmentedListGeometry.standaloneListSlotForIndex(
                                index, _jobs.length),
                        cornerRadius: 18,
                        onTap: () => unawaited(_open(job, head: false)),
                        child: ListTile(
                          leading: const CircleAvatar(
                              child: Icon(Icons.check_rounded)),
                          title: Text(cuttingJobTitle(job)),
                          subtitle: Text(_subtitle(job)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );

  Widget _queueBody(BuildContext context, {required bool history}) {
    final refresh = history ? _readHistory : _read;
    if ((history ? _historyError : _error) case final error?) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(error, textAlign: TextAlign.center),
          TextButton(
            onPressed: () => unawaited(refresh()),
            child: const Text('Qayta urinish'),
          ),
        ]),
      );
    }

    final jobs = history
        ? _historyJobs
        : _loading
            ? null
            : _jobs;
    if (jobs == null) {
      return const Center(child: AppLoadingIndicator());
    }

    final query = _search.text;
    final matching = jobs.indexed.where((entry) {
      if (history) return true;
      final job = entry.$2;
      return searchMatches(query, [
        cuttingJobTitle(job),
        for (final order in job.plan.orders) order.label,
      ]);
    });
    // A paused roll may be moved down in the plan while still on the machine.
    // Keep it reachable even when the worker displays only the first few rows.
    final attached = history
        ? null
        : matching.where((entry) => entry.$2.occupiesMachine).firstOrNull;
    final visible = attached != null && attached.$1 != 0
        ? [attached, ...matching.where((entry) => entry.$1 != attached.$1)]
        : matching;
    final items = (_queueLimit == WorkerQueueLimitStore.allLimit
            ? visible
            : visible.take(_queueLimit))
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkerQueueLimitFilter(limit: _queueLimit, onChanged: _changeLimit),
        Expanded(
          child: AppRefreshIndicator(
            onRefresh: refresh,
            allowRefreshOnShortContent: true,
            child: WorkerQueueList<(int, PreparationCuttingJob)>(
              scrollKey: PageStorageKey(history
                  ? 'preparation-worker-history'
                  : 'preparation-worker-sequence'),
              items: items,
              itemId: (entry) => history
                  ? 'preparation-history-job-${entry.$2.id}'
                  : 'preparation-cut-job-${entry.$2.id}',
              bottomPadding: MediaQuery.viewPaddingOf(context).bottom + 136,
              heading: history ? null : 'Jamoa navbati',
              emptyMessage: query.trim().isNotEmpty
                  ? 'Qidiruvga mos bichim topilmadi.'
                  : history
                      ? 'Bichimlar tarixi bo‘sh.'
                      : 'Navbatda bichim yo‘q.',
              physics: const TopRefreshScrollPhysics(),
              rowBuilder: (context, entry, _, slot) => _queueRow(
                  context, entry.$2, entry.$1, slot,
                  history: history),
            ),
          ),
        ),
      ],
    );
  }

  Widget _queueRow(BuildContext context, PreparationCuttingJob job, int index,
      M3SegmentVerticalSlot slot,
      {required bool history}) {
    final theme = Theme.of(context);
    final completed = job.status == 'completed';
    final identity = history
        ? 'preparation-history-job-${job.id}'
        : 'preparation-cut-job-${job.id}';
    final accent = history
        ? completed
            ? productionSequenceInProgressAccent
            : productionSequencePausedAccent
        : switch (job.status) {
            'in_progress' => productionSequenceInProgressAccent,
            'paused' => productionSequencePausedAccent,
            _ => null,
          };
    return ProductionSequenceRow(
      slot: slot,
      identity: identity,
      index: index,
      cover: OrderCoverImage(
        displayName: job.plan.material,
        heroTag: identity,
      ),
      title: TransferItemTitle(
        code: '',
        title: cuttingJobTitle(job),
        identity: identity,
        theme: theme,
        scheme: theme.colorScheme,
      ),
      subtitle: history
          ? '${(job.completion?.rolls ?? job.detachedRolls).length} ta rulon · ${completed ? 'Tugallangan' : 'Tugallanmoqda'}'
          : _subtitle(job),
      backgroundColor:
          accent == null ? null : productionSequenceTint(context, accent),
      onTap: history
          ? () => unawaited(showPreparationCuttingHistory(context, job))
          : () => unawaited(_open(job, head: _isQueueHead(job))),
      onLongPress: history || preparationCuttingMenuActions(job).isEmpty
          ? null
          : () =>
              unawaited(_open(job, head: _isQueueHead(job), showActions: true)),
    );
  }

  String _subtitle(PreparationCuttingJob job) {
    final completion = job.completion;
    if (completion != null) {
      final metres =
          completion.rolls.fold(0.0, (total, roll) => total + roll.metres);
      return '${completion.rolls.length} ta rulon · ${preparationCuttingNumber(metres)} m';
    }
    return '${job.plan.orders.length} ta buyurtma · ${preparationCuttingStatus(job)}';
  }
}
