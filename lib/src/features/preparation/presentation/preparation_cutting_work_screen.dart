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
import '../../../core/widgets/feedback/worker_corrections.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/forms/app_search_field.dart';
import '../../production/presentation/widgets/production_queue_page.dart';
import '../../production/presentation/widgets/worker_queue_limit_filter.dart';
import '../../production/presentation/widgets/worker_queue_list.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_history_sheet.dart';
import 'preparation_cutting_job_sheet.dart';
import '../../../core/realtime/worker_live_connection.dart';
import 'preparation_navigation.dart';
import 'widgets/preparation_cutting_job_row.dart';
import 'widgets/preparation_cutting_warehouse_picker.dart';

class PreparationCuttingWorkScreen extends StatefulWidget {
  const PreparationCuttingWorkScreen({super.key});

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
    AppSession.instance.operationalProfile?.role.name,
    AppSession.instance.operationalProfile?.ref,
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
  late final TabController _tabs;
  bool _showHistory = false;
  final _activeQueue = ValueNotifier<List<PreparationCuttingJob>>(const []);
  final _live = WorkerListSync<CuttingWorkerSnapshot>();
  CuttingWorkerSnapshot? _snapshot;
  bool _validating = false;
  Map<String, String> get _window =>
      workerWindowQuery(_queueLimit, _search.text);
  WorkerWindowCache get _cache =>
      WorkerWindowCache(jsonEncode(['cutting-v2', _window]));
  Timer? _searchDebounce;
  bool _foreground = true;
  bool _loading = true;
  bool _openingSheet = false;
  int _generation = 0;
  int _readsInFlight = 0;
  int _historyRequest = 0;
  bool _readingHistory = false;
  String? _historyError;
  String? _error;

  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs = TabController(length: 2, vsync: this)..addListener(_tabChanged);
    unawaited(_loadLimit().then((_) => _read(restore: true)));
    unawaited(_loadWarehouse());
    AppSession.instance.revision.addListener(_sessionChanged);
  }

  @override
  void dispose() {
    AppSession.instance.revision.removeListener(_sessionChanged);
    _live.clear();
    _activeQueue.dispose();
    _searchDebounce?.cancel();
    _tabs.dispose();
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
      final warehouse = await pickPreparationWorkerWarehouse(
        context,
        warehouses: _warehouses,
        selected: _activeWarehouse,
        nameOf: (row) => row.name,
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
    unawaited(_refresh());
    unawaited(WorkerQueueLimitStore.save(_accountKey, value)
        .catchError((Object _) {}));
  }

  void _tabChanged() {
    final showHistory = _tabs.index == 1;
    if (!_current || _showHistory == showHistory) return;
    _searchDebounce?.cancel();
    _showHistory = showHistory;
    if (_snapshot?.supportsDelta != true || _historyJobs == null) {
      unawaited(_refresh());
    }
  }

  void _searchChanged() {
    _historyRequest++;
    _readingHistory = false;
    _searchDebounce?.cancel();
    setState(() {
      _historyJobs = null;
      _historyError = null;
    });
    if (_snapshot?.supportsDelta == true) {
      _searchDebounce =
          workerQueueSearch(_search.text, (_) => unawaited(_read()));
    } else if (_showHistory) {
      _searchDebounce = Timer(const Duration(milliseconds: 250), _readHistory);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _current) {
      final current = _snapshot;
      if (current != null &&
          current.supportsDelta &&
          !_validating &&
          _readsInFlight == 0 &&
          _lastWindow == jsonEncode(_window)) {
        _follow(current);
      } else {
        unawaited(_refresh());
      }
    } else {
      _live.stop();
      _generation++;
    }
  }

  Future<void> _refresh({bool quiet = false}) =>
      _showHistory && _snapshot?.supportsDelta != true
          ? _readHistory(quiet: quiet)
          : _read(quiet: quiet);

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
      preparationCanOpen(_jobs, job.id);

  String? _lastWindow;

  void _sessionChanged() {
    if (!_current) _denied();
  }

  void _denied() {
    _live.clear();
    _generation++;
    _historyRequest++;
    if (!mounted) return;
    _activeQueue.value = const [];
    setState(() {
      _snapshot = null;
      _jobs = const [];
      _warehouses = const [];
      _historyJobs = null;
      _historyError = _error = 'Tayyorlov jamoasi navbati mavjud emas.';
      _loading = false;
    });
  }

  void _applyQueue(CuttingWorkerSnapshot value, {bool restored = false}) {
    _snapshot = value;
    _validating = restored;
    if (!restored) _activeQueue.value = value.jobs;
    setState(() {
      _jobs = value.jobs;
      _warehouses = value.warehouses;
      if (value.supportsDelta) {
        _historyJobs = value.history;
        _historyError = null;
      }
      _error = null;
      _loading = false;
    });
  }

  void _follow(CuttingWorkerSnapshot value, {bool restored = false}) {
    final window = _window;
    _lastWindow = jsonEncode(window);
    _live.follow(
        initial: value,
        cache: _cache,
        restored: restored,
        active: () => _foreground && _current,
        source: (snapshot) =>
            MobileApi.instance.cuttingWorkerLive(snapshot, window),
        apply: _applyQueue,
        encode: (value) => value.toCache(),
        reload: () => _read(),
        denied: _denied);
  }

  void _committed(PreparationCuttingJob job) {
    if (!_current) return;
    if (_snapshot?.supportsDelta != true) {
      unawaited(_read());
      return;
    }
    _live.actions.expect(
        confirmed: () =>
            !_current ||
            _jobs.any(
                (row) => row.id == job.id && row.revision >= job.revision) ||
            (job.status == 'completed' &&
                !_jobs.any((row) => row.id == job.id)),
        reload: () => unawaited(_read()));
  }

  Future<void> _read({bool quiet = false, bool restore = false}) async {
    if (!_current || !_foreground || (quiet && _readsInFlight > 0)) return;
    _live.stop();
    _readsInFlight++;
    final generation = ++_generation;
    final window = _window;
    final cache = _cache;
    bool active() => _current && generation == _generation && _foreground;
    try {
      if (restore) {
        var restoring = true;
        await cache.restore((data) {
          if (!active() || !restoring) return;
          final saved = CuttingWorkerSnapshot.fromJson(data);
          if (!saved.supportsDelta) return;
          _applyQueue(saved, restored: true);
          _follow(saved, restored: true);
        }).timeout(const Duration(milliseconds: 500), onTimeout: () {});
        restoring = false;
        if (!active() || _validating) return;
      }
      final queue =
          await MobileApi.instance.preparationCuttingQueue(window: window);
      if (!active()) return;
      _applyQueue(queue);
      if (queue.supportsDelta) {
        cache.save(queue.toCache());
        _follow(queue);
      }
    } catch (error) {
      if (!active()) return;
      if (error is MobileApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        cache.discard();
        _denied();
        return;
      }
      if (!quiet || _jobs.isEmpty) {
        setState(() {
          _error = cuttingWorkError(error);
          _loading = false;
        });
      }
      if (isWorkerConnectionError(error)) {
        unawaited(_live.connection.retry().then((_) {
          if (active()) unawaited(_read());
        }));
      }
    } finally {
      _readsInFlight--;
    }
  }

  Future<void> _open(
    PreparationCuttingJob job, {
    required bool head,
    bool showActions = false,
  }) async {
    if (!_current || _openingSheet || _validating) return;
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
          queue: _activeQueue,
          onChanged: _read,
          onCommitted: _committed,
          initialAction: initialAction,
          warehouse: _activeWarehouse,
        ),
      );
      if (_current && _snapshot?.supportsDelta != true) {
        await _read(quiet: true);
      }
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

  @override
  Widget build(BuildContext context) => AppShell(
        title: 'Bichimlar navbati',
        subtitle: '',
        nativeTopBar: true,
        actions: [_warehouseAction()],
        automaticallyImplyNativeLeading: false,
        preferDrawerLeading: false,
        nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
        profileActionListenable: _searchFocus,
        showProfileActionResolver: () => !_searchFocus.hasFocus,
        titleWidget: AppSearchField(
          controller: _search,
          focusNode: _searchFocus,
          hintText: context.l10n.productionText('worker.queue.search.open'),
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
        contentPadding: EdgeInsets.zero,
        drawer: const PreparationWorkerDrawer(tab: PreparationWorkerTab.queue),
        bottom: const PreparationWorkerDock(tab: PreparationWorkerTab.queue),
        child: ListenableBuilder(
          listenable: AppSession.instance.revision,
          builder: (context, _) => !_current
              ? const SizedBox.shrink()
              : WorkerQueueTabs(
                  controller: _tabs,
                  isScrollable: false,
                  labels: const ['Navbat', 'Tugallangan'],
                  children: [
                    _queueBody(context, history: false),
                    _queueBody(context, history: true),
                  ],
                ),
        ),
      );

  Widget _queueBody(BuildContext context, {required bool history}) {
    final refresh =
        history && _snapshot?.supportsDelta != true ? _readHistory : _read;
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

  Future<void> _openHistory(PreparationCuttingJob job,
      {bool reopen = false}) async {
    bool current() =>
        _current &&
        _showHistory &&
        !_validating &&
        _historyJobs?.any((item) =>
                item.id == job.id &&
                item.revision == job.revision &&
                item.workerId == job.workerId &&
                item.controlState == job.controlState &&
                item.status == job.status) ==
            true;
    if (_openingSheet || !current()) return;
    _openingSheet = true;
    _searchFocus.unfocus();
    try {
      if (!reopen) {
        await showPreparationCuttingHistory(context, job, isCurrent: current);
        return;
      }
      final attempted = await previewWorkerReactivation(
        context: context,
        apparatus: 'preparation',
        orderId: job.id.toString(),
        batchId: job.revision.toString(),
        preparation: true,
        isCurrent: () => current() && ModalRoute.isCurrentOf(context) == true,
        identityFor: (_) => 'Bichim #${job.id} · ${cuttingJobTitle(job)}',
        action: 'Ishni qayta ochish',
        explanation:
            'Bichim pauzada qayta ochiladi. Avval chiqarilgan rulonlar va hisobotlar saqlanadi.',
        showDenialDetails: false,
      );
      if (attempted && _current) await _refresh();
    } finally {
      _openingSheet = false;
    }
  }

  Widget _queueRow(BuildContext context, PreparationCuttingJob job, int index,
      M3SegmentVerticalSlot slot,
      {required bool history}) {
    final completed = job.status == 'completed';
    final identity = history
        ? 'preparation-history-job-${job.id}'
        : 'preparation-cut-job-${job.id}';
    return PreparationCuttingJobRow(
      job: job,
      slot: slot,
      identity: identity,
      index: index,
      history: history,
      subtitle: history
          ? '${(job.completion?.rolls ?? job.detachedRolls).length} ta rulon · ${completed ? 'Tugallangan' : 'Tugallanmoqda'}'
          : cuttingJobSubtitle(job),
      onTap: history
          ? () => unawaited(_openHistory(job))
          : () => unawaited(_open(job, head: _isQueueHead(job))),
      onLongPress: history
          ? completed && job.completion != null && job.controlState == 'active'
              ? () => unawaited(_openHistory(job, reopen: true))
              : null
          : preparationCuttingMenuActions(job).isEmpty
              ? null
              : () => unawaited(
                  _open(job, head: _isQueueHead(job), showActions: true)),
    );
  }
}
