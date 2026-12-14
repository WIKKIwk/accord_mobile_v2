part of '../production_orders_screen.dart';

extension _WorkerQueueWindowState on _ProductionOrdersScreenState {
  String get _workerQueuePreferenceAccount {
    final profile = AppSession.instance.profile;
    return jsonEncode([MobileApi.baseUrl, profile?.role.name, profile?.ref]);
  }

  Future<void> _loadWorkerQueueLimit() async {
    try {
      final value =
          await WorkerQueueLimitStore.load(_workerQueuePreferenceAccount);
      if (mounted) _workerQueueLimit = value;
    } catch (_) {
      // An unavailable device preference must not block production reads.
    }
  }

  void _onOrdersSearchChanged(String value) {
    _applyStateChange(() => _searchQuery = value);
    if (_adminPaging) {
      _adminSearchChanged(value);
      return;
    }
    if (!widget.workerMode) return;
    _scheduleWorkerQueueSearch(value);
  }

  void _scheduleWorkerQueueSearch(String value) {
    _workerQueueSearchDebounce?.cancel();
    if (_showingRezkaOrders) return;
    _workerQueueSearchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final query = String.fromCharCodes(value.trim().runes.take(120));
      if (query == _workerServerSearch) return;
      unawaited(_changeWorkerQueueWindow(search: query));
    });
  }

  Future<void> _changeWorkerQueueWindow({int? limit, String? search}) async {
    if (!widget.workerMode || !mounted) return;
    if (limit != null && !WorkerQueueLimitStore.choices.contains(limit)) return;
    final nextLimit = limit ?? _workerQueueLimit;
    final nextSearch = search ?? _workerServerSearch;
    if (nextLimit == _workerQueueLimit && nextSearch == _workerServerSearch) {
      return;
    }
    final pendingInitial = _initialRefresh;
    final generation = ++_workerQueueWindowGeneration;
    _stopWorkerLiveStream();
    _queueSnapshotGeneration++;
    _updateScreenState(() {
      _workerQueueLimit = nextLimit;
      _workerServerSearch = nextSearch;
      _canonicalQueueSnapshot = null;
      _sheetQueueSnapshot.value = null;
      _lastAppliedSnapshotRevision = null;
      _queueSnapshotNeedsReconcile = true;
      _queueSnapshotContractError = true;
      // Keep action guards until the new window is confirmed, and show the
      // existing connection progress while its cached rows await the server.
      _reconnectingOrderReads.add(_OrdersReadSection.queue);
      _loading = true;
      _loadError = null;
    });
    if (limit != null) {
      unawaited(WorkerQueueLimitStore.save(_workerQueuePreferenceAccount, limit)
          .catchError((Object _) {}));
    }
    // An older initial read must finish and be discarded before a new one can
    // join the shared initial-read future. Socket generations reject old deltas.
    await pendingInitial;
    if (!mounted ||
        !_workerForeground ||
        generation != _workerQueueWindowGeneration) {
      return;
    }
    await _startWorkerLive();
  }
}
