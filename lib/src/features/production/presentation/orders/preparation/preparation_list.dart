part of '../production_orders_screen.dart';

enum _PreparationMetric {
  remaining('Bichilmagan metraj', 'Qoldiq'),
  queued('Jarayondagi metraj', 'Jarayonda'),
  ready('Tayyor metraj', 'Tayyor');

  const _PreparationMetric(this.label, this.shortLabel);
  final String label;
  final String shortLabel;

  double metres(PreparationLayerProgress progress) => switch (this) {
        remaining => progress.remaining,
        queued => progress.queued,
        ready => progress.ready,
      };
}

/// Material-scoped order list for the preparation master.
class _PreparationOrdersListState extends State<ProductionOrdersScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollController = ScrollController();
  final _listRevision = ValueNotifier<int>(0);
  PreparationOrderListWindow? _window;
  static const _phases = ['free', 'active', 'ready'];
  late final _phaseTabs = TabController(length: _phases.length, vsync: this);
  String _phase = _phases.first;
  bool _readyFilterExpanded = false;
  bool get _isReadyTab => _phase == 'ready' || _phase == 'marked';
  bool get _canChangeMark => _phase == 'free' || _phase == 'marked';
  String get _markAction => _phase == 'marked' ? 'Rejasizga qaytarish' : 'Bichilgan';
  TabController? _materialTabs;
  List<PreparationResponsibility> _materials = const [];
  ({String epoch, String scope})? _legacyMaterialRead;
  final _rows = <PreparationOrderListRow>[];
  final _presentationOrders = <String, ProductionMapSaved>{};
  final _imagesEnabled = <String>{};
  StreamSubscription<Object>? _live;
  Timer? _reconnect;
  Timer? _searchDebounce;
  Future<void>? _read;
  String _scope = '';
  String _search = '';
  String? _materialId;
  int? _micron;
  Map<int, int> _micronCounts = const {};
  bool _micronExpanded = false;
  String? _error;
  _CutMode? _cutMode;
  Map<String, dynamic>? _cutSettings;
  bool _cutSettingsLoading = false;
  String? _cutSettingsError;
  int _cutRequest = 0, _cutRevision = 0, _runIndex = 0;
  final _chosenOrders = <String>{};
  final _cutSelection = <String, String>{};
  bool _confirmingCut = false;
  Map<String, int> _manualLanes = {};
  bool _cutDetailsExpanded = false;
  bool _manualCutCollapsed = false;
  List<_MicronRun> _cutRuns = [];
  _MicronRun? _manualCutDraft;
  bool _cutHasUnplanned = false;
  List<_MicronRun> _variantCutRuns = [];
  bool _variantCutApproved = false;
  bool _cutComputing = false;
  final _submittedCutIds = <String>{};
  String? _submittingCutId;

  void _updateCut(VoidCallback change) => setState(change);
  int _generation = 0;
  int _liveGeneration = 0;
  int _reconnectAttempt = 0;
  bool _loading = true;
  bool _foreground = true;
  String? _watchOrderId;
  List<PreparationOrderMaterialLayer>? _watchedLayers;
  bool _watchDenied = false;
  bool _reloadQueued = false;
  bool _forceReloadQueued = false;

  PreparationOrdersWarmStore get _store => PreparationOrdersWarmStore.instance;

  bool get _current => mounted && _scope == currentSessionReadScope();

  @override
  void initState() {
    super.initState();
    _scope = currentSessionReadScope();
    WidgetsBinding.instance.addObserver(this);
    AppSession.instance.revision.addListener(_sessionChanged);
    _scrollController.addListener(_scrollChanged);
    final cached = _store.peek();
    if (cached != null) _applyWindow(cached, persist: false, keepLoading: true);
    final read = _reload();
    // Optional disk storage must never hold up the network or the first frame.
    unawaited(_restoreCached(_generation, _search, _materialId, _micron));
    unawaited(read);
  }

  Future<void> _restoreCached(
      int generation, String search, String? materialId, int? micron) async {
    if (_rows.isNotEmpty) return;
    final cached = await _store.restore(
        phase: _phase, search: search, materialId: materialId, micron: micron);
    if (!_current ||
        generation != _generation ||
        search != _search ||
        materialId != _materialId ||
        micron != _micron ||
        _window != null ||
        _read == null ||
        _error != null ||
        cached == null) {
      return;
    }
    _applyWindow(cached, persist: false, keepLoading: _read != null);
  }

  bool _canSelectCut(PreparationOrderListRow row) =>
      _current && _canChangeMark && _cutMode == null &&
      !_confirmingCut && !_loading && _error == null && row.cutKey.isNotEmpty;

  void _toggleAlreadyCut(PreparationOrderListRow row) {
    if (!_canSelectCut(row)) return;
    if (_cutSelection.length >= 200 && !_cutSelection.containsKey(row.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('200 tagacha buyurtma tanlang.')));
      return;
    }
    setState(() {
      if (_cutSelection.remove(row.id) == null) _cutSelection[row.id] = row.cutKey;
    });
  }

  Future<void> _confirmCutChange() async {
    if (!_current || _confirmingCut || _cutSelection.isEmpty ||
        !_canChangeMark || _loading || _error != null) {
      return;
    }
    final phase = _phase;
    final undo = phase == 'marked';
    final selection = Map.of(_cutSelection);
    final material = _materialId == null ? null : _window?.selectedMaterialId;
    if (_materialId != null && (material == null || material.isEmpty)) return;
    final scope = _window?.scope;
    setState(() => _confirmingCut = true);
    try {
      final yes = await showM3ConfirmDialog(
        context: context,
        title: _markAction,
        message: undo
            ? 'Rostdan ham rejasizga qaytarasizmi?'
            : 'Rostdan ham bichilgan deb tasdiqlaysizmi?',
        confirmLabel: 'Ha',
        cancelLabel: 'Yo‘q',
      );
      if (yes != true || !mounted || !_current || _window?.scope != scope ||
          _phase != phase || !mapEquals(selection, _cutSelection) || _error != null ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final store = _store;
      await MobileApi.instance.markPreparationOrdersCut(
          selection, materialId: material, undo: undo);
      if (_scope != currentSessionReadScope()) return;
      // The store synchronously retires old reads and serializes disk writes.
      // Invalidate even if the user left this page during the request.
      unawaited(store.invalidateAfterCut());
      if (!mounted) return;
      _generation++;
      _stopLive();
      _read = null;
      _reloadQueued = false;
      _forceReloadQueued = false;
      setState(() {
        _cutSelection.clear();
        _rows.clear();
        _window = null;
      });
      await _reload(force: true);
    } catch (error) {
      if (!mounted || !_current) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          error is MobileApiException ? error.message : 'Tasdiqlab bo‘lmadi. Qayta urinib ko‘ring.')));
      await _reload(force: true);
    } finally {
      if (mounted) setState(() => _confirmingCut = false);
    }
  }

  bool _sameRow(PreparationOrderListRow a, PreparationOrderListRow b) =>
      a.id == b.id &&
      a.code == b.code &&
      a.orderNumber == b.orderNumber &&
      a.documentOrderNumber == b.documentOrderNumber &&
      a.title == b.title &&
      a.customerName == b.customerName &&
      a.imageId == b.imageId &&
      a.position == b.position;

  void _applyWindow(PreparationOrderListWindow next,
      {bool persist = true, bool keepLoading = false}) {
    final selected = _selectionCount;
    final before = _window;
    if (next.materialId == null &&
        !next.hasMaterialMetadata &&
        before != null &&
        before.hasMaterialMetadata &&
        before.scope == next.scope &&
        before.epoch == next.epoch) {
      next = next.copyWith(materials: before.materials);
    }
    final previous = {for (final row in _rows) row.id: row};
    final ids = next.rows.map((row) => row.id).toSet();
    setState(() {
      if (_window != null && _window!.scope != next.scope) {
        unawaited(_store.invalidateAfterCut());
      }
      if (_window != null &&
          (_window!.selectedMaterialId != next.selectedMaterialId ||
              _window!.scope != next.scope ||
              _window!.epoch != next.epoch)) {
        _clearCutSelection();
        _cutSelection.clear();
      }
      if (next.materialId == null && !next.mixedCutting && _cutMode != null) {
        _cutMode = null;
        _cutRequest++;
      }
      if (_cutMode == _CutMode.manual &&
          _micron == null &&
          !setEquals(
              _micronCounts.keys.toSet(), next.micronCounts.keys.toSet())) {
        _manualLanes.clear();
      }
      if (_cutSelection.isNotEmpty) {
        final keys = {for (final row in next.rows) row.id: row.cutKey};
        _cutSelection.removeWhere((id, key) => keys[id] != key);
      }
      _setMaterialTabs(next.materials, next.selectedMaterialId);
      _micronCounts = next.micronCounts;
      _window = next;
      _rows
        ..clear()
        ..addAll(next.rows);
      _presentationOrders.removeWhere((id, _) => !ids.contains(id));
      _imagesEnabled.retainAll(ids);
      for (final row in next.rows) {
        final old = previous[row.id];
        if (old == null || !_sameRow(old, row)) {
          _presentationOrders[row.id] = row.toPresentationOrder();
        }
      }
      _loading = keepLoading;
      _error = null;
      // An open editor owns a draft even before its first confirmed edit.
      // Keep its run and revision across a refresh of the same cutting inputs.
      if (!_cutDataReady ||
          _cutForEditor == null ||
          before?.mixedCutting != next.mixedCutting ||
          (_micron == null &&
              !setEquals(before?.micronCounts.keys.toSet(),
                  next.micronCounts.keys.toSet())) ||
          previous.length != next.rows.length ||
          next.rows.any((row) {
            final old = previous[row.id];
            return old == null || old.lastJob != row.lastJob ||
                old.cuttingWidthMm != row.cuttingWidthMm ||
                old.cuttingLengthM != row.cuttingLengthM ||
                !listEquals(old.cuttingMicrons, row.cuttingMicrons) ||
                !mapEquals(old.remainingMetres, row.remainingMetres);
          })) {
        _replan();
      }
    });
    _listRevision.value++;
    _notifyRemovedSelections(selected);
    if (persist) _store.remember(next, search: _search);
    if (next.materialId == null && !next.hasMaterialMetadata) {
      unawaited(_loadLegacyMaterialTabs(next));
    }
    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current || generation != _generation) return;
      if (!_imagesEnabled.containsAll(ids)) {
        setState(() => _imagesEnabled.addAll(ids));
      }
    });
  }

  Future<void> _loadLegacyMaterialTabs(PreparationOrderListWindow window) async {
    final key = (epoch: window.epoch, scope: window.scope);
    if (_legacyMaterialRead == key) return;
    _legacyMaterialRead = key;
    try {
      // Older ERP releases attach assignments only to a material-filtered read.
      final response = await MobileApi.instance.preparationOrders(
          materialId: '', limit: 1);
      final current = _window;
      if (!_current ||
          current == null ||
          current.materialId != null ||
          current.hasMaterialMetadata ||
          current.epoch != key.epoch ||
          current.scope != key.scope ||
          (response.materials.isEmpty && current.total != 0)) {
        return;
      }
      final restored = current.copyWith(materials: response.materials);
      setState(() {
        _window = restored;
        _setMaterialTabs(restored.materials, '');
      });
      _store.remember(restored, search: _search);
    } catch (_) {
      // The combined list remains usable if the optional labels request fails.
    } finally {
      if (_legacyMaterialRead == key) _legacyMaterialRead = null;
    }
  }

  void _setMaterialTabs(
      List<PreparationResponsibility> materials, String selected) {
    _materials = materials;
    if (materials.isEmpty) {
      _micronCounts = const {};
      _micronExpanded = false;
      _materialTabs?.dispose();
      _materialTabs = null;
      return;
    }
    final selectedIndex =
        materials.indexWhere((material) => material.materialId == selected);
    final index = selectedIndex + 1;
    final length = materials.length + 1;
    if (_materialTabs?.length != length) {
      _materialTabs?.dispose();
      _materialTabs = TabController(
          length: length, initialIndex: index, vsync: this);
    } else if (_materialTabs!.index != index) {
      _materialTabs!.index = index;
    }
  }

  void _sessionChanged() {
    if (_current) return;
    _generation++;
    _stopLive();
    if (!mounted) return;
    setState(() {
      _cutSelection.clear();
      _setMaterialTabs(const [], '');
      _window = null;
      _rows.clear();
      _presentationOrders.clear();
      _imagesEnabled.clear();
      _loading = false;
      _error = 'Akkaunt o‘zgargan. Sahifani qayta oching.';
    });
    _listRevision.value++;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      if (_current) unawaited(_reload());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      _stopLive();
    }
  }

  void _scrollChanged() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 300 &&
        _window?.nextCursor != null &&
        _read == null &&
        _error == null) {
      unawaited(_loadMore());
    }
  }

  Future<void> _reload({bool force = false}) {
    final pending = _read;
    if (pending != null) {
      _reloadQueued = true;
      _forceReloadQueued |= force;
      return pending;
    }
    return _loadPage(force: force);
  }

  Future<void> _loadMore() {
    if (_read != null || _window?.nextCursor == null) {
      return _read ?? Future.value();
    }
    return _loadPage(append: true);
  }

  Future<void> _loadPage({bool append = false, bool force = false}) {
    if (!_current) return Future.value();
    final generation = ++_generation;
    final search = _search;
    final materialId = _materialId;
    final phase = _phase;
    final micron = _micron;
    final previous = _window;
    final retainedLength = append ? 0 : _rows.length;
    final cursor = append ? previous?.nextCursor : null;
    _stopLive();
    final refreshingCut = _cutForEditor != null;
    setState(() {
      _loading = true;
      _error = null;
    });
    if (refreshingCut) _listRevision.value++;
    late final Future<void> pending;
    pending = () async {
      try {
        var next = await _store.read(
            phase: phase,
            search: search,
            materialId: materialId,
            micron: micron,
            cursor: cursor,
            baseline: append ? null : previous,
            fresh: true,
            force: force);
        if (!_current || generation != _generation) return;
        if (append &&
            (next.version != previous!.version ||
                next.scope != previous.scope ||
                next.epoch != previous.epoch)) {
          _reloadQueued = true;
          return;
        }
        final pageRows = [...next.rows];
        // Refresh the already visible prefix, preserving deep scroll and an
        // open sheet from a later page. Every page must share one revision.
        final baseline = next;
        final retainedPrefix = max(retainedLength, _rows.length);
        while (!append &&
            (_cutMode != null || pageRows.length < retainedPrefix) &&
            next.nextCursor != null) {
          final usedCursor = next.nextCursor;
          final following = await _store.read(
              phase: phase,
              search: search,
              materialId: materialId,
              micron: micron,
              cursor: usedCursor,
              fresh: true);
          if (!_current || generation != _generation) return;
          if (following.version != baseline.version ||
              following.scope != baseline.scope ||
              following.epoch != baseline.epoch ||
              following.nextCursor == usedCursor ||
              following.rows.isEmpty) {
            throw const MobileApiException(
                code: 'preparation_orders_changed',
                statusCode: 409,
                message: 'Buyurtmalar o‘zgardi. Qayta yuklang.');
          }
          pageRows.addAll(following.rows);
          next = following;
        }
        final existingIds =
            append ? _rows.map((row) => row.id).toSet() : <String>{};
        if (pageRows.any((row) => !existingIds.add(row.id)) ||
            (append && next.nextCursor != null && next.nextCursor == cursor)) {
          throw const MobileApiException(
              code: 'preparation_orders_invalid',
              message: 'Buyurtmalar yuklanmadi. Qayta urinib ko‘ring.');
        }
        // The window always describes the whole visible prefix, including its
        // final cursor. Cache restores, 304s and live deltas share this baseline.
        _applyWindow(next.copyWith(rows: [
          if (append) ..._rows,
          ...pageRows,
        ]));
        // Paint every visible text row before any thumbnail provider is
        // mounted. Offscreen rows remain unbuilt by the sliver list.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_current || generation != _generation) return;
          _connectLive();
        });
      } catch (error) {
        if (!_current || generation != _generation) return;
        if (append && error is MobileApiException && error.statusCode == 409) {
          _reloadQueued = true;
        } else {
          setState(() {
            _error = error is MobileApiException
                ? error.message
                : 'Buyurtmalar yuklanmadi. Qayta urinib ko‘ring.';
            if (error is MobileApiException &&
                (error.statusCode == 401 || error.statusCode == 403)) {
              _setMaterialTabs(const [], '');
              _window = null;
              _cutSelection.clear();
              _rows.clear();
              _presentationOrders.clear();
              _imagesEnabled.clear();
              unawaited(_store.forget(
                  phase: phase,
                  search: search, materialId: materialId, micron: micron));
            }
          });
          _listRevision.value++;
        }
      } finally {
        if (_current && generation == _generation) {
          setState(() => _loading = false);
        }
      }
    }()
        .whenComplete(() {
      if (!identical(_read, pending)) return;
      _read = null;
      if (_current && _foreground && _reloadQueued) {
        _reloadQueued = false;
        final force = _forceReloadQueued;
        _forceReloadQueued = false;
        unawaited(_reload(force: force));
      }
    });
    _read = pending;
    return pending;
  }

  void _stopLive() {
    _liveGeneration++;
    _reconnect?.cancel();
    _reconnect = null;
    unawaited(_live?.cancel());
    _live = null;
  }

  void _connectLive() {
    if (!_current || !_foreground || _window == null || _error != null) return;
    _stopLive();
    final generation = _liveGeneration;
    void reconnect() {
      if (!_current ||
          !_foreground ||
          generation != _liveGeneration ||
          widget.liveEventsLoader != null) {
        return;
      }
      _reconnect?.cancel();
      _reconnect =
          Timer(liveReconnectDelay(_reconnectAttempt++), () {
        if (_current && generation == _liveGeneration) _connectLive();
      });
    }

    final Stream<Object> source = widget.liveEventsLoader?.call() ??
        MobileApi.instance.preparationOrdersLive(_window!,
            watchOrderId: _watchOrderId,
            search: _search, length: max(30, _rows.length));
    _live = source.listen((event) {
      if (!_current || generation != _liveGeneration || event is! Map) return;
      _reconnectAttempt = 0;
      if (event['type'] == 'invalidate' || event['resync'] == true) {
        _stopLive();
        unawaited(_reload());
      } else if (event['type'] == 'error') {
        _stopLive();
        setState(() {
          _setMaterialTabs(const [], '');
          _window = null;
          _cutSelection.clear();
          _rows.clear();
          _presentationOrders.clear();
          _imagesEnabled.clear();
          _error = 'Buyurtmalarga kirish huquqi o‘zgargan. Qayta yuklang.';
        });
        _listRevision.value++;
        unawaited(_store.forget(
            phase: _phase,
            search: _search, materialId: _materialId, micron: _micron));
      } else {
        _applyLiveEvent(event.cast<String, dynamic>());
      }
    }, onError: (Object _, StackTrace __) => reconnect(), onDone: reconnect);
  }

  void _applyWatchedLayers(Map<String, dynamic> event) {
    if (_watchOrderId == null ||
        event['watch_order_id'] != _watchOrderId ||
        !event.containsKey('watched_layers')) {
      return;
    }
    final layers = event['watched_layers'];
    _watchDenied = layers is! List;
    _watchedLayers = _watchDenied ? null : parsePreparationOrderMaterialLayers(layers);
  }

  void _applyLiveEvent(Map<String, dynamic> event) {
    final before = _window;
    if (before == null) return;
    if (event['epoch'] == before.epoch &&
        event['rev'] is int &&
        (event['rev'] as int) < before.revision) {
      return;
    }
    if (event['type'] == 'list_delta' &&
        event['epoch'] == before.epoch &&
        event['scope'] == before.scope &&
        event['version'] == before.version) {
      return;
    }
    try {
      switch (event['type']) {
        case 'ready':
        case 'checkpoint':
          if (event['epoch'] != before.epoch ||
              event['scope'] != before.scope ||
              (event['version'] != null &&
                  event['version'] != before.version) ||
              event['rev'] is! int) {
            throw const FormatException('Preparation baseline changed');
          }
          if (event.containsKey('watched_layers')) {
            _applyWatchedLayers(event);
            _listRevision.value++;
          }
          final revision = event['rev'] as int;
          if (revision < before.revision) return;
          // A checkpoint validates the existing rows without rebuilding them,
          // remounting thumbnails or restarting the socket.
          if (revision != before.revision) {
            _window = before.copyWith(revision: revision);
            _store.remember(_window!, search: _search);
          }
          if (_error != null) setState(() => _error = null);
        case 'list_snapshot':
          final next = PreparationOrderListWindow.fromJson(event);
          if (next.phase != _phase || next.search != _search ||
              next.materialId != _materialId ||
              next.micron != _micron) {
            throw const FormatException('Preparation query changed');
          }
          _applyWatchedLayers(event);
          _generation++;
          _applyWindow(next);
          if (_cutMode != null && next.nextCursor != null) unawaited(_reload());
        case 'list_delta':
          final next = before.applyLiveDelta(event);
          if (next.phase != _phase || next.search != _search ||
              next.materialId != _materialId ||
              next.micron != _micron) {
            throw const FormatException('Preparation query changed');
          }
          _applyWatchedLayers(event);
          _generation++;
          _applyWindow(next);
          if (_cutMode != null && next.nextCursor != null) unawaited(_reload());
      }
    } catch (_) {
      // A missing baseline gets one shared HTTP repair, with no repeated
      // invalidation loop while that read is running.
      _stopLive();
      unawaited(_reload());
    }
  }

  int get _selectionCount => _chosenOrders.length + _manualLanes.length;

  void _notifyRemovedSelections(int previous) {
    final removed = previous - _selectionCount;
    if (removed <= 0 || !_current) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('$removed ta buyurtma yangi shartlarga mos kelmagani uchun tanlovdan chiqarildi.'),
    ));
  }

  void _changeQuery(String search, String? materialId, {int? micron}) {
    final selected = _selectionCount;
    final compatible = _cutMode != null && materialId == _materialId &&
        (_cutMode != _CutMode.manual || micron == _micron);
    _searchDebounce?.cancel();
    _generation++;
    _read = null;
    _reloadQueued = false;
    _forceReloadQueued = false;
    _stopLive();
    setState(() {
      _cutSelection.clear();
      _clearCutSelection(keepOrders: compatible);
      if (materialId == null && (_materialId != null || !_mixedCutting)) {
        _cutMode = null;
        _cutRequest++;
      }
      _search = search.trim().toLowerCase();
      if (_materialId != materialId) {
        _micronCounts = const {};
        _micronExpanded = false;
      }
      _materialId = materialId;
      _micron = micron;
      _window = null;
      _rows.clear();
      _presentationOrders.clear();
      _imagesEnabled.clear();
      _loading = true;
    });
    _listRevision.value++;
    _notifyRemovedSelections(selected);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    final cached =
        _store.peek(phase: _phase, search: _search, materialId: _materialId, micron: _micron);
    if (cached != null) _applyWindow(cached, persist: false, keepLoading: true);
    final read = _reload();
    unawaited(_restoreCached(_generation, _search, _materialId, _micron));
    unawaited(read);
  }

  void _searchChanged(String text) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (_current) _changeQuery(text, _materialId, micron: _micron);
    });
  }

  Widget _buildMicronFilter() {
    final microns = _micronCounts.keys.toList()..sort();
    return ExpandableFilterChip<int>(
      chipKey: const ValueKey('preparation-micron-filter'),
      label: context.l10n.uiText('Qalinlik'),
      emptyLabel: _micron == null ? 'Barchasi' : '$_micron µm',
      icon: Icons.filter_alt_outlined,
      selectedValue: _micron,
      options: [
        const FilterChipOption(value: 0, label: 'Barchasi'),
        for (final micron in microns)
          FilterChipOption(
            key: ValueKey('preparation-micron-$micron'),
            value: micron,
            label: '$micron µm (${_micronCounts[micron]})',
          ),
      ],
      expanded: _micronExpanded,
      onToggle: () => setState(() {
        _readyFilterExpanded = false;
        _micronExpanded = !_micronExpanded;
      }),
      onSelect: (value) {
        final micron = value == 0 ? null : value;
        setState(() => _micronExpanded = false);
        if (micron != _micron) {
          _changeQuery(_searchController.text, _materialId, micron: micron);
        }
      },
    );
  }

  Widget _buildReadyFilter() => ExpandableFilterChip<String>(
        chipKey: const ValueKey('preparation-ready-filter'),
        label: 'Holat',
        emptyLabel: 'Bichilgan',
        icon: Icons.filter_alt_outlined,
        selectedValue: _phase,
        options: const [
          FilterChipOption(value: 'ready', label: 'Bichilgan'),
          FilterChipOption(value: 'marked', label: 'Belgilangan'),
        ],
        expanded: _readyFilterExpanded,
        onToggle: () => setState(() {
          _micronExpanded = false;
          _readyFilterExpanded = !_readyFilterExpanded;
        }),
        onSelect: _setPhase,
      );

  void _changePhase(int index) => _setPhase(_phases[index]);

  void _setPhase(String phase) {
    if (_readyFilterExpanded) setState(() => _readyFilterExpanded = false);
    if (_phase == phase) return;
    _phase = phase;
    _cutMode = null;
    _cutRequest++;
    _micronExpanded = false;
    _changeQuery(_searchController.text, _materialId, micron: _micron);
  }

  Widget _withMaterialTabs(Widget list) {
    final controller = _materialTabs;
    return Column(
      children: [
        ProductionOrdersTabBar(
          controller: _phaseTabs,
          labels: [
            context.l10n.uiText('Rejasiz'),
            context.l10n.uiText('Jarayonda'),
            context.l10n.uiText('Tayyor'),
          ],
          fitLabels: true,
          onTap: _changePhase,
        ),
        if (controller != null)
          ProductionOrdersTabBar(
            controller: controller,
            labels: [
              'Barchasi',
              ..._materials.map((material) => material.materialName),
            ],
            isScrollable: controller.length > 4,
            onTap: (index) {
              final id = index == 0 ? null : _materials[index - 1].materialId;
              final selected = _window?.selectedMaterialId;
              final current = selected == '' ? null : selected ?? _materialId;
              if (id != current) {
                _changeQuery(_searchController.text, id);
              }
            },
          ),
        if (controller != null && _materialId == null && !_mixedCutting &&
            !_isReadyTab && _window != null && _materials.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text('Bichish uchun yuqoridan xomashyoni tanlang.',
                style: Theme.of(context).textTheme.bodySmall),
          ),
        Expanded(child: list),
      ],
    );
  }

  _PreparationMetric? get _metric => switch (_phase) {
        'free' => _PreparationMetric.remaining,
        'active' => _PreparationMetric.queued,
        'ready' => _PreparationMetric.ready,
        _ => null,
      };

  List<PreparationOrderMaterialLayer> _selectedLayers(
      List<PreparationOrderMaterialLayer> layers) {
    final material = _materials
        .where((item) => item.materialId == _window?.selectedMaterialId)
        .firstOrNull;
    return [
      for (final layer in layers)
        if ((_micron == null || layer.micron == _micron) &&
            (material == null || layer.materialName == material.materialName))
          layer,
    ];
  }

  Future<void> _showDetail(PreparationOrderListRow row) async {
    if (!_current || _watchOrderId != null) return;
    _watchOrderId = row.id;
    _connectLive();
    final listScope = _window!.scope;
    bool current() =>
        _current &&
        _window?.scope == listScope &&
        !_watchDenied &&
        (_watchedLayers != null || _rows.any((item) => item.id == row.id));
    double? baseMetraj;
    double? orderKg;
    Future<AdminApparatusQueueSnapshot> load() async {
      final snapshot = await MobileApi.instance.preparationOrderDetail(row.id);
      if (!current()) {
        throw const MobileApiException(
            code: 'preparation_order_changed',
            message: 'Buyurtma o‘zgargan. Qayta oching.');
      }
      final map = snapshot.maps.single.map;
      final templates = snapshot.calculationTemplates.values.toList();
      baseMetraj = await loadProductionOrderBaseLength(map, templates);
      orderKg = productionOrderKg(map, templates);
      return snapshot;
    }

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: false,
        shape: _orderDetailSheetShape,
        clipBehavior: Clip.antiAlias,
        sheetAnimationStyle: AppMotion.sheetEaseOut,
        builder: (_) => ValueListenableBuilder<int>(
          valueListenable: _listRevision,
          builder: (_, __, ___) => _AdminInitialDetailHost(
            isCurrent: current,
            load: load,
            onReady: (_) {},
            builder: (detail, error, retry) {
              final saved = detail?.maps.single ??
                  _presentationOrders[row.id] ??
                  row.toPresentationOrder();
              return _ReadOnlyOrderDetailSheet(
                order: saved,
                detailPending: detail == null,
                detailError: error,
                onRetryDetail: retry,
                baseMetraj: baseMetraj ?? saved.map.baseLength,
                orderKg: orderKg ?? saved.map.orderKg,
                preparationMetric: _metric,
                preparationMaterialLayers: _selectedLayers(
                  _watchedLayers ??
                      (detail?.preparationMaterialLayers.isNotEmpty == true
                          ? detail!.preparationMaterialLayers
                          : row.materialLayers),
                ),
                customerName:
                    detail?.orderCustomers[row.id] ?? row.customerName,
                queueStatesByApparatus: detail?.queueStates ?? const {},
                stageStatesByOrderId: detail?.stageStates ?? const {},
                queueActionControlsByApparatus:
                    detail?.queueActionControls ?? const {},
                initialOrderControls: detail?.orderControls ?? const {},
                allowWipQrReprint: false,
              );
            },
          ),
        ),
      );
    } finally {
      _watchOrderId = null;
      _watchedLayers = null;
      _watchDenied = false;
      if (mounted) _connectLive();
    }
  }

  @override
  Widget build(BuildContext context) {
    final window = _window;
    final showCutSummary = _current && _cutMode != null;
    final manual = showCutSummary && _cutMode == _CutMode.manual;
    final showIndex = !manual || MediaQuery.sizeOf(context).width >= 360;
    final trailingSpace = showCutSummary ? 8.0 : MediaQuery.viewPaddingOf(context).bottom + 136;
    final rowIndices = {
      for (var index = 0; index < _rows.length; index++)
        ValueKey('preparation-order-${_rows[index].id}'): index,
    };
    const pageTitle = 'Buyurtmalar va bichim';
    final page = AppShell(
      drawer: PreparationDrawer(
        selectedRouteName: AppRoutes.supplySequence,
        onNavigate: (route) =>
            Navigator.of(context).pushReplacementNamed(route),
      ),
      title: pageTitle,
      subtitle: '',
      nativeTopBar: true,
      automaticallyImplyNativeLeading: false,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      profileActionListenable: _searchFocus,
      showProfileActionResolver: () => !_searchFocus.hasFocus,
      titleWidget: AppSearchField(
        pageTitle: pageTitle,
        controller: _searchController,
        focusNode: _searchFocus,
        hintText: 'Buyurtmalar navbatidan qidirish',
        onChanged: _searchChanged,
        onClear: () {
          _searchController.clear();
          _searchChanged('');
        },
        onBack: () {
          if (_cutSelection.isNotEmpty) {
            setState(_cutSelection.clear);
            return;
          }
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.pop();
          } else {
            navigator.pushReplacementNamed(AppRoutes.preparation);
          }
        },
      ),
      bottom: PreparationDock(
        showPrimaryFab: !showCutSummary,
        primaryFabActions: _current && (!_isReadyTab || _cutSelection.isNotEmpty)
            ? _cutActions
            : null,
      ),
      bottomDockFadeStrength: null,
      contentPadding: EdgeInsets.zero,
      child: _cutLayout(manual, showCutSummary, _withMaterialTabs(
            _loading && _rows.isEmpty
                ? const Align(
                    alignment: Alignment.topCenter,
                    child: _OrdersConnectionProgress())
                : AppRefreshIndicator(
                    onRefresh: () => _reload(force: true),
                    allowRefreshOnShortContent: true,
                    child: CustomScrollView(
                      key: const ValueKey('preparation-orders-list'),
                      controller: _scrollController,
                      physics: const TopRefreshScrollPhysics(),
                      slivers: [
                        if (_isReadyTab)
                          SliverToBoxAdapter(child: _buildReadyFilter()),
                        if (_materialTabs != null &&
                            (_micronCounts.isNotEmpty || _micron != null))
                          SliverToBoxAdapter(child: _buildMicronFilter()),
                        if (_error != null)
                          SliverToBoxAdapter(
                              child: AppRetryState(
                            message: _error!,
                            onRetry: _reload,
                          )),
                        if (_rows.isEmpty && _error == null)
                          const SliverToBoxAdapter(
                              child: Padding(
                            padding: EdgeInsets.all(24),
                            child: UrduAwareText('Mos buyurtma topilmadi.'),
                          )),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                          sliver: SliverList.builder(
                            itemCount: _rows.length,
                            findChildIndexCallback: (key) => rowIndices[key],
                            itemBuilder: (context, index) {
                              final row = _rows[index];
                              final controls = _cutControls(row);
                              final tile = _SequenceOrderRow(
                                slot: M3SegmentedListGeometry
                                    .standaloneListSlotForIndex(
                                        index, _rows.length),
                                order: _presentationOrders[row.id]!,
                                showIndex: showIndex,
                                showApparatusCount: false,
                                imagesEnabled:
                                    _imagesEnabled.contains(row.id),
                                index: index,
                                position: row.position,
                                readOnly: true,
                                canReorder: false,
                                customerName: row.customerName,
                                apparatusLabel: _cutRowLabel(row, manual),
                                onTap: controls.onTap,
                                onLongPress: _canSelectCut(row)
                                    ? () => _toggleAlreadyCut(row) : null,
                                trailing: controls.trailing,
                              );
                              return Padding(
                                key: ValueKey('preparation-order-${row.id}'),
                                padding: const EdgeInsets.only(
                                    bottom: M3SegmentedListGeometry.gap),
                                child: tile,
                              );
                            },
                          ),
                        ),
                        if (_loading)
                          const SliverToBoxAdapter(
                              child: Center(child: AppLoadingIndicator()))
                        else if (window?.nextCursor != null && _error == null)
                          SliverToBoxAdapter(
                              child: Center(
                                  child: TextButton(
                            onPressed: _loadMore,
                            child: const UrduAwareText('Yana yuklash'),
                          ))),
                        SliverToBoxAdapter(
                            child: SizedBox(height: trailingSpace)),
                      ],
                    ),
                  ))),
    );
    return PopScope(
      canPop: _cutSelection.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _cutSelection.isNotEmpty) setState(_cutSelection.clear);
      },
      child: page,
    );
  }

  @override
  void dispose() {
    _phaseTabs.dispose();
    _materialTabs?.dispose();
    _generation++;
    _stopLive();
    _searchDebounce?.cancel();
    AppSession.instance.revision.removeListener(_sessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    _listRevision.dispose();
    super.dispose();
  }
}
