part of '../production_orders_screen.dart';

class _AdminOrderWindow {
  _AdminOrderWindow(this.request, this.account, this.liveId);
  final String liveId;
  bool awaitingLive = false;
  bool cacheNeedsValidation = false;
  final AdminProductionOrderPageRequest request;
  final String account;
  final storage = PageStorageBucket();
  List<AdminProductionOrderPage> pages = [];
  List<AdminProductionOrderPage>? sequencePendingPages;
  Future<void>? inFlight;
  String? error;
  int invalidation = 0;
  int validated = 0;
  bool get dirty => validated < invalidation;
  bool get loaded => pages.isNotEmpty;
  String? get cursor => pages.lastOrNull?.nextCursor;
  int get total => pages.firstOrNull?.total ?? 0;
  int get length => pages.fold(0, (sum, page) => sum + page.length);
  Map<String, int> get sequencePositions => {
        for (final page in pages) ...page.sequencePositions,
      };
  Map<String, AdminSequenceListRow> get sequenceRows => {
        for (final page in pages) ...page.sequenceRows,
      };
  List<ProductionMapSaved> get orders => [
        for (final page in pages)
          for (final id in page.orderIds)
            if (page.isSequenceList)
              page.sequenceRows[id]!.toPresentationOrder()
            else if (page.isOrdersList)
              page.orderRows[id]!.toPresentationOrder()
            else
              ...?page.snapshot?.maps.where((saved) => saved.map.id == id),
      ];
}

extension _AdminOrdersPaging on _ProductionOrdersScreenState {
  bool get _adminPagingCandidate =>
      !widget.workerMode &&
      !widget.supplyViewerMode &&
      !widget.readOnly &&
      !widget.qolipTasksMode &&
      !widget.materialTasksMode &&
      (widget.queueSnapshotLoader == null || widget.orderPageLoader != null);

  String get _adminPageAccount => jsonEncode([
        MobileApi.baseUrl,
        AppSession.instance.token,
        _sequenceWriteScope,
      ]);

  String _pageApparatus(AdminApparatus? apparatus) =>
      _isMoveUnassignedApparatus(apparatus)
          ? 'unassigned'
          : apparatus?.id.trim() ?? '';

  _AdminOrderWindow _adminWindow(String view,
      {String apparatus = '', String target = ''}) {
    final account = _adminPageAccount;
    final key =
        jsonEncode([account, view, apparatus, target, _adminPageSearch]);
    return _adminWindows.putIfAbsent(
        key,
        () => _AdminOrderWindow(
            AdminProductionOrderPageRequest(
                view: view,
                apparatus: apparatus,
                target: target,
                search: _adminPageSearch),
            account, 'w${++_adminWindowSerial}'));
  }

  List<_AdminOrderWindow> _adminModuleWindows(_OpenedOrderModule module) =>
      switch (module) {
        _OpenedOrderModule.sequence => [
            if (_selectedApparatus != null)
              _adminWindow('sequence', apparatus: _selectedApparatus!.id),
          ],
        _OpenedOrderModule.orders => [_adminWindow('orders')],
        _OpenedOrderModule.closed => [_adminWindow('closed')],
        _OpenedOrderModule.move => [
            if (_moveTopApparatus != null && _moveBottomApparatus != null) ...[
              _adminWindow('move',
                  apparatus: _pageApparatus(_moveTopApparatus),
                  target: _pageApparatus(_moveBottomApparatus)),
              _adminWindow('move',
                  apparatus: _pageApparatus(_moveBottomApparatus),
                  target: _pageApparatus(_moveTopApparatus)),
            ],
          ],
        _OpenedOrderModule.audit => [_adminWindow('audit')],
      };

  Future<void> _startAdminPaging() async {
    try {
      await _restoreAdminPageCacheFromDisk();
      if (!mounted) return;
      if (!_adminCacheRestored) await _joinAdminWarmSequence();
      if (!mounted) return;
      if (_adminCacheRestored) {
        _adminCacheRestored = false;
        await _ensureAdminModule(_module);
        if (!mounted) return;
        _updateScreenState(() => _loading = false);
        if (!_adminWarmAdopted) unawaited(_refreshCachedAdminApparatus());
        unawaited(_refreshCompletionRequests());
        // The session store prepares missing hidden prefixes independently;
        // the active module never waits for that background chain.
        return;
      }
      await SequenceApparatusStore.instance.loadSavedApparatusId();
      final apparatus = await _readOrdersApparatus();
      if (!mounted) return;
      _updateScreenState(() {
        _apparatus = apparatus;
        _workerCatalogReady = true;
        _syncSelectedSequenceApparatus(apparatus);
        _syncMoveApparatusDefaults(apparatus);
      });
      await _ensureAdminModule(_module);
      if (!mounted) return;
      _updateScreenState(() => _loading = false);
      // Completion notifications are small and must not gate the first queue.
      unawaited(_refreshCompletionRequests());
      // Hidden prefixes continue through the session's background chain.
    } catch (error) {
      if (mounted) _applyInitialProductionMapLoadError(error);
    }
  }

  Future<void> _ensureAdminModule(_OpenedOrderModule module,
      {bool refresh = false}) async {
    if (!_adminPaging || !mounted) return;
    _adminWindows
        .removeWhere((_, window) => window.account != _adminPageAccount);
    await Future.wait([
      for (final window in _adminModuleWindows(module))
        if (!window.loaded || refresh || window.dirty ||
            (window.cacheNeedsValidation && (_adminWindowLiveFallback ||
                window.pages.any((page) => page.wireValue == null))))
          _loadAdminWindow(window),
    ]);
    _adoptPreparedAdminPages();
    if (module == _module) {
      _scheduleAdminWindowSubscription();
      // Full Move pages may already be in RAM. Defer their optional derived
      // metrics until that module is actually selected.
      for (final window in _adminModuleWindows(module)) {
        for (final page in window.pages) {
          unawaited(_loadAdminPageMetrics(page, window.account));
        }
      }
    }
    for (final apparatus in _adminSequenceAcks.keys.toList()) {
      _settleAdminSequenceWrite(apparatus);
    }
  }

  Future<void> _refreshAdminPagedView() async {
    if (!_workerCatalogReady) return _startAdminPaging();
    for (final window in _adminModuleWindows(_module)) {
      await _loadAdminWindow(window, force: _queueSnapshotNeedsReconcile);
    }
    // A reorder may finish after its apparatus/tab was changed.
    for (final apparatus in _sequenceNeedsSnapshot.toList()) {
      await _loadAdminWindow(_adminWindow('sequence', apparatus: apparatus),
          force: true);
    }
  }

  Future<void> _loadAdminWindow(_AdminOrderWindow window,
      {bool append = false, bool force = false}) {
    if (!mounted || window.account != _adminPageAccount) return Future.value();
    if (window.inFlight != null) {
      // A mutation's reconciliation must read after an older request.
      // Otherwise a 304 from before the write could leave queued moves waiting.
      return force
          ? window.inFlight!.then((_) => _loadAdminWindow(window, force: true))
          : window.inFlight!;
    }
    if (append && (!window.loaded || window.cursor == null)) {
      return Future.value();
    }
    final future = _readAdminWindow(window, append: append, force: force);
    window.inFlight = future;
    if (mounted) _updateScreenState(() {});
    return future.whenComplete(() {
      window.inFlight = null;
      _saveAdminPageCache();
      _scheduleAdminWindowSubscription();
      if (mounted) _updateScreenState(() {});
    });
  }

  Future<void> _readAdminWindow(_AdminOrderWindow window,
      {required bool append, required bool force}) async {
    _syncAdminWarmSession();
    final readScope = currentSessionReadScope();
    final loader =
        widget.orderPageLoader ?? MobileApi.instance.adminProductionOrderPage;
    var appendRead = append;
    final wanted = window.length + (append ? 20 : 0);
    for (var attempt = 0; attempt < 3; attempt++) {
      final invalidation = window.invalidation;
      try {
        // Selection promotes only this request, without waiting for the
        // background chain or duplicating its identical in-flight read.
        final warmScope = _adminPageWarmScope(window);
        if (attempt == 0 &&
            !append &&
            !force &&
            !window.loaded &&
            !window.dirty &&
            !_adminWindowLiveFallback &&
            warmScope != null) {
          AdminProductionOrderPage? warm;
          try {
            warm = _sequenceWarmStore.peekPage(warmScope, window.request) ??
                await _sequenceWarmStore.preparePage(warmScope, window.request);
          } catch (error) {
            final transient = error is TimeoutException ||
                error is http.ClientException ||
                (error is MobileApiException &&
                    error.statusCode != 401 &&
                    error.statusCode != 403 &&
                    (error.code == 'order_page_changed' ||
                        error.statusCode == 408 ||
                        error.statusCode == 429 ||
                        (error.statusCode ?? 0) >= 500));
            if (!transient) rethrow;
          }
          if (!mounted ||
              !_adminForeground ||
              window.account != _adminPageAccount ||
              readScope != currentSessionReadScope()) {
            return;
          }
          if (warmScope != _adminPageWarmScope(window)) {
            // A same-account session refresh replaced the shared preparation
            // while this window joined it. Join the current generation.
            if (_adminPageWarmScope(window) == null) return;
            attempt = -1;
            continue;
          }
          if (window.invalidation == invalidation &&
              warm != null &&
              _adoptAdminWarmPage(window, warm,
                  prioritized: _adminModuleWindows(_module).contains(window))) {
            return;
          }
        }
        var cursor = appendRead ? window.cursor : null;
        final staged =
            appendRead ? [...window.pages] : <AdminProductionOrderPage>[];
        do {
          final page = await loader(AdminProductionOrderPageRequest(
            view: window.request.view,
            apparatus: window.request.apparatus,
            target: window.request.target,
            search: window.request.search,
            cursor: cursor,
            ifVersion: !appendRead &&
                    cursor == null &&
                    attempt == 0 &&
                    !force &&
                    !window.dirty &&
                    window.loaded
                ? window.pages.first.version
                : null,
          ));
          if (!mounted || window.account != _adminPageAccount ||
              readScope != currentSessionReadScope()) {
            return;
          }
          if (page == null) {
            if (window.invalidation != invalidation) {
              throw const MobileApiException(
                  code: 'order_page_changed', message: 'Navbat yangilandi');
            }
            _updateScreenState(() {
              window.error = null;
              if (window.cacheNeedsValidation) {
                window.cacheNeedsValidation = false;
                window.awaitingLive = false;
                _rebuildAdminPageState();
              }
            });
            return;
          }
          if (_retiredSnapshotEpochs.contains(page.epoch) ||
              (_adminLiveEpoch == page.epoch &&
                  (page.revision ?? -1) < _adminLiveRevision) ||
              (_adminLiveEpoch.isNotEmpty &&
                  _adminLiveEpoch != _lastAppliedSnapshotEpoch &&
                  page.epoch == _lastAppliedSnapshotEpoch) ||
              _adminPageBehindSequenceMoves(page)) {
            throw const MobileApiException(
                code: 'order_page_changed', message: 'Navbat yangilandi');
          }
          final expectedOffset = staged.fold<int>(0, (n, p) => n + p.length);
          if (page.offset != expectedOffset ||
              (staged.isNotEmpty && staged.first.version != page.version)) {
            throw const MobileApiException(
                code: 'order_page_changed', message: 'Navbat yangilandi');
          }
          final previousIds = {
            for (final p in staged) ...[
              ...p.orderIds,
              ...p.pendingOrders.map((o) => o.id),
              ...p.closedOrders.map((o) => o.orderId),
            ],
          };
          if ([
            ...page.orderIds,
            ...page.pendingOrders.map((o) => o.id),
            ...page.closedOrders.map((o) => o.orderId)
          ].any(previousIds.contains)) {
            throw const MobileApiException(
                code: 'order_page_changed', message: 'Navbat yangilandi');
          }
          staged.add(page);
          cursor = page.nextCursor;
          // Appending consumes exactly one page. A revision change refreshes
          // only the previously requested range, atomically, before displaying it.
          if (appendRead) break;
        } while (cursor != null &&
            staged.fold<int>(0, (n, p) => n + p.length) < wanted);
        _updateScreenState(() {
          final epoch = staged.first.epoch;
          if (!_adminWarmAdopted && window.request.view != 'sequence' &&
              _adminModuleWindows(_module).contains(window)) {
            _adminEarlyTabEpoch = epoch;
          }
          if (_lastAppliedSnapshotEpoch.isEmpty) {
            _lastAppliedSnapshotEpoch = epoch;
          }
          if (epoch.isNotEmpty &&
              _lastAppliedSnapshotEpoch.isNotEmpty &&
              epoch != _lastAppliedSnapshotEpoch) {
            _retiredSnapshotEpochs.add(_lastAppliedSnapshotEpoch);
            for (final cached in _adminWindows.values) {
              if (cached != window) cached.pages = [];
            }
            _sequenceRevisions.clear();
            _sequenceVersions.clear();
            _adminSequenceAcks.clear();
            _adminSequenceAckWindows.clear();
            _cancelAdminSequenceSyncTimers();
            _lastAppliedSnapshotEpoch = epoch;
            if (_retiredSnapshotEpochs.contains(_adminLiveEpoch)) {
              _adminLiveEpoch = epoch;
              _adminLiveRevision = staged.first.revision ?? -1;
            }
          }
          window.sequencePendingPages = null;
          window.pages = staged;
          if (window.cacheNeedsValidation) window.awaitingLive = false;
          window.cacheNeedsValidation = false;
          window.validated = window.invalidation;
          window.error = null;
          if (window.request.view == 'sequence') {
            _sequenceNeedsSnapshot.remove(window.request.apparatus);
          }
          // Retain active tabs and pending writes; bound inactive apparatus/
          // search caches so browsing many scopes cannot accumulate every order.
          final pinned = {
            for (final module in _OpenedOrderModule.values)
              ..._adminModuleWindows(module),
          };
          if (_adminWindows.length > 16) {
            for (final entry in _adminWindows.entries.toList()) {
              if (_adminWindows.length <= 16) break;
              if (entry.value != window &&
                  !pinned.contains(entry.value) &&
                  entry.value.inFlight == null &&
                  !_pendingSequenceMoves
                      .containsKey(entry.value.request.apparatus)) {
                _adminWindows.remove(entry.key);
              }
            }
          }
          _rebuildAdminPageState();
          _loadError = null;
          _loading = false;
          _queueSnapshotContractError = false;
        });
        final rememberScope = _adminPageWarmScope(window);
        if (rememberScope != null && !window.dirty) {
          _sequenceWarmStore.rememberPage(
              rememberScope, window.request, staged.first);
        }
        for (final page in staged) {
          unawaited(_loadAdminPageMetrics(page, window.account));
        }
        return;
      } catch (error) {
        if (!mounted || window.account != _adminPageAccount ||
            readScope != currentSessionReadScope()) {
          return;
        }
        if (error is MobileApiException &&
            (error.statusCode == 401 || error.statusCode == 403)) {
          ProductionOrderPageCache.instance.invalidate(_adminCacheVisit);
        }
        final changedWhileReading = window.invalidation != invalidation;
        final retryable = error is TimeoutException ||
            error is http.ClientException ||
            (error is MobileApiException &&
                (error.code == 'order_page_changed' ||
                    error.statusCode == 408 ||
                    error.statusCode == 429 ||
                    (error.statusCode ?? 0) >= 500));
        if (changedWhileReading &&
            retryable &&
            window.dirty &&
            _adminForeground &&
            _adminModuleWindows(_module).contains(window)) {
          // A newer socket event still needs its own read. Coalesce events
          // into this request, keeping the requested row count and one read
          // at a time. The old revision's retry limit must not lose that event.
          attempt = -1;
          appendRead = false;
          continue;
        }
        if (error is MobileApiException &&
            error.code == 'order_page_changed' &&
            !changedWhileReading &&
            attempt < 2) {
          appendRead = false;
          continue;
        }
        _updateScreenState(() {
          window.error = error is MobileApiException
              ? error.message
              : 'Buyurtmalar yuklanmadi';
          _loading = false;
        });
        return;
      }
    }
  }

  bool _adminActiveWindowVersionsMatch() {
    final pages = [
      for (final window in _adminModuleWindows(_module)) ...window.pages,
    ];
    if (pages.isEmpty) return false;
    final first = pages.first;
    return pages.every((page) =>
        page.epoch == first.epoch && page.revision == first.revision);
  }

  void _rebuildAdminPageState() {
    _resetAdminSequenceSyncAccount();
    for (final entry in _adminSequenceAcks.entries.toList()) {
      final window = _adminSequenceAckWindows[entry.key];
      if (window != null && _adminWindowCoversSequenceAck(window, entry.value)) {
        _adminSequenceAcks.remove(entry.key);
        _adminSequenceAckWindows.remove(entry.key);
        _adminSequenceSyncTimers.remove(entry.key)?.cancel();
      }
    }
    // Windows keep their own ordered membership. The shared dictionaries only
    // cache card/detail data, with newer revisions winning for the same order.
    final windows = _adminWindows.values
        .where((w) => w.account == _adminPageAccount)
        .toList();
    final snapshots = [
      for (final w in windows)
        for (final p in w.pages)
          if (p.snapshot != null) p.snapshot!
    ]..sort((a, b) => (a.revision ?? 0).compareTo(b.revision ?? 0));
    final maps = <String, ProductionMapSaved>{};
    final mapRevisions = <String, int>{};
    final acknowledgedRevisions = Map.of(_sequenceRevisions);
    final acknowledgedVersions = Map.of(_sequenceVersions);
    _sequenceVersions.clear();
    _sequenceRevisions.clear();
    _queueStatesByApparatus.clear();
    _queueActionControlsByApparatus.clear();
    _stageStatesByOrderId.clear();
    _orderStatusesByOrderId.clear();
    _orderControlsByOrderId.clear();
    _stageOrderControls.clear();
    _earlyClosingOrderIds.clear();
    _frozenOrdersByApparatus.clear();
    _visibleOrderIdsByApparatus.clear();
    _customerByMapId = {};
    _sequenceByApparatus.clear();
    for (final snapshot in snapshots) {
      for (final map in snapshot.maps) {
        final id = map.map.id;
        maps[id] = map;
        if ((snapshot.revision ?? 0) > (mapRevisions[id] ?? -1)) {
          for (final states in _queueStatesByApparatus.values) {
            states.remove(id);
          }
          for (final controls in _queueActionControlsByApparatus.values) {
            controls.remove(id);
          }
          for (final ids in _visibleOrderIdsByApparatus.values) {
            ids.remove(id);
          }
          for (final orders in _frozenOrdersByApparatus.values) {
            orders.removeWhere((o) => o.orderId == id);
          }
          mapRevisions[id] = snapshot.revision ?? 0;
        }
        // Omitted overrides mean active, including after an unfreeze.
        _orderControlsByOrderId.remove(id);
        _stageOrderControls.removeWhere((control) => control.orderId == id);
        _earlyClosingOrderIds.remove(id);
      }
      _sequenceVersions.addAll(snapshot.sequenceVersions);
      _sequenceRevisions.addAll(snapshot.sequenceRevisions);
      _queuePoliciesByApparatus.addAll(snapshot.queuePolicies);
      _orderStatusesByOrderId.addAll(snapshot.orderStatuses);
      _orderControlsByOrderId.addAll(snapshot.orderControls);
      _stageOrderControls.addAll(snapshot.stageOrderControls);
      _earlyClosingOrderIds.addAll(snapshot.earlyClosingOrderIds);
      _stageStatesByOrderId.addAll(snapshot.stageStates);
      _customerByMapId.addAll(snapshot.orderCustomers);
      for (final entry in snapshot.queueStates.entries) {
        _queueStatesByApparatus
            .putIfAbsent(entry.key, () => {})
            .addAll(entry.value);
      }
      for (final entry in snapshot.queueActionControls.entries) {
        _queueActionControlsByApparatus
            .putIfAbsent(entry.key, () => {})
            .addAll(entry.value);
      }
      for (final entry in snapshot.frozenOrdersByApparatus.entries) {
        final values =
            _frozenOrdersByApparatus.putIfAbsent(entry.key, () => []);
        values.removeWhere(
            (old) => entry.value.any((next) => next.orderId == old.orderId));
        values.addAll(entry.value);
      }
      for (final entry in snapshot.visibleOrderIds.entries) {
        final values =
            _visibleOrderIdsByApparatus.putIfAbsent(entry.key, () => []);
        values.addAll(entry.value.where((id) => !values.contains(id)));
      }
    }
    for (final window in windows.where((w) =>
        w.request.view == 'sequence' &&
        w.request.search == _adminPageSearch &&
        w.loaded)) {
      _sequenceByApparatus[window.request.apparatus] = [
        for (final p in window.pages)
          if (p.isSequenceList)
            ...p.orderIds
          else
            ...?p.snapshot?.sequences[window.request.apparatus],
      ];
      final apparatus = window.request.apparatus;
      final ack = _adminSequenceAcks[apparatus];
      if (ack != null) {
        if (_adminWindowCoversSequenceAck(window, ack)) {
          _adminSequenceAcks.remove(apparatus);
          _adminSequenceAckWindows.remove(apparatus);
          _adminSequenceSyncTimers.remove(apparatus)?.cancel();
        } else {
          // Background pages must not undo a confirmed move while this
          // apparatus's visible window is still waiting for reconciliation.
          _sequenceByApparatus[apparatus] = ack.orderIds;
        }
      }
    }
    // Summary rows are presentation data, never full canonical snapshots.
    for (final window in windows.where((w) => w.loaded)) {
      for (final page in window.pages.where((p) => p.isSequenceList)) {
        final apparatus = window.request.apparatus;
        for (final entry in page.sequenceRevisions.entries) {
          if (entry.value >= (_sequenceRevisions[entry.key] ?? -1)) {
            _sequenceRevisions[entry.key] = entry.value;
            _sequenceVersions[entry.key] = page.sequenceVersions[entry.key]!;
          }
        }
        _queuePoliciesByApparatus.addAll(page.queuePolicies);
        for (final row in page.sequenceRows.values) {
          _customerByMapId[row.id] = row.customerName;
          _queueStatesByApparatus.putIfAbsent(apparatus, () => {})[row.id] =
              row.queueState;
        }
      }
    }
    for (final entry in acknowledgedRevisions.entries) {
      if (entry.value > (_sequenceRevisions[entry.key] ?? -1)) {
        _sequenceRevisions[entry.key] = entry.value;
        if (acknowledgedVersions[entry.key] != null) {
          _sequenceVersions[entry.key] = acknowledgedVersions[entry.key]!;
        }
      }
    }
    for (final window in windows.where((w) => w.loaded)) {
      for (final page in window.pages.where((p) => p.isOrdersList)) {
        for (final row in page.orderRows.values) {
          _customerByMapId[row.id] = row.customerName;
        }
      }
    }
    _orders = maps.values.toList();
    final ordersWindow = _adminWindow('orders');
    _pendingOrders = [for (final p in ordersWindow.pages) ...p.pendingOrders];
    _closedOrders = [
      for (final p in _adminWindow('closed').pages) ...p.closedOrders
    ];
    final auditPages = _adminWindow('audit').pages;
    final report = auditPages.firstOrNull?.workflowAudit;
    _workflowAudit = report == null
        ? null
        : AdminProductionWorkflowAuditReport(
            ok: report.ok,
            checkedOrderCount: report.checkedOrderCount,
            checkedBatchCount: report.checkedBatchCount,
            checkedSessionCount: report.checkedSessionCount,
            totalViolations: report.totalViolations,
            violations: [
              for (final page in auditPages) ...?page.workflowAudit?.violations
            ],
          );
    _baseMetrajByMapId = {
      for (final o in _orders)
        if ((o.map.baseLength ?? 0) > 0 || _baseMetrajByMapId[o.map.id] != null)
          o.map.id: (o.map.baseLength ?? 0) > 0
              ? o.map.baseLength!
              : _baseMetrajByMapId[o.map.id]!
    };
    _orderKgByMapId = {
      for (final o in _orders)
        if ((o.map.orderKg ?? 0) > 0 || _orderKgByMapId[o.map.id] != null)
          o.map.id: (o.map.orderKg ?? 0) > 0
              ? o.map.orderKg!
              : _orderKgByMapId[o.map.id]!
    };
    _adminMetricSignatures.removeWhere((id, _) => !maps.containsKey(id));
    if (snapshots.isNotEmpty) {
      _rememberSnapshotVersion(snapshots.last);
      // A revision only certifies the current window's rows. Hidden cached
      // pages must not make an old detail row appear to cover a newer action.
      final activeSnapshots = [
        for (final window in _adminModuleWindows(_module))
          for (final page in window.pages)
            if (page.snapshot != null) page.snapshot!,
      ];
      final currentIds = {
        for (final snapshot in activeSnapshots)
          for (final map in snapshot.maps) map.map.id
      };
      Map<String, T> current<T>(Map<String, T> values) => {
            for (final entry in values.entries)
              if (currentIds.contains(entry.key)) entry.key: entry.value
          };
      final currentRevision = activeSnapshots.isEmpty
          ? null
          : activeSnapshots.map((s) => s.revision ?? 0).reduce(min);
      _canonicalQueueSnapshot = AdminApparatusQueueSnapshot(
        sequences: {
          for (final e in _sequenceByApparatus.entries)
            e.key: e.value.where(currentIds.contains).toList()
        },
        sequenceVersions: Map.of(_sequenceVersions),
        sequenceRevisions: Map.of(_sequenceRevisions),
        visibleOrderIds: {
          for (final e in _visibleOrderIdsByApparatus.entries)
            e.key: e.value.where(currentIds.contains).toList()
        },
        queueStates: {
          for (final e in _queueStatesByApparatus.entries)
            e.key: current(e.value)
        },
        queuePolicies: Map.of(_queuePoliciesByApparatus),
        stageFreezeSupported: activeSnapshots.isNotEmpty &&
            activeSnapshots.every((snapshot) => snapshot.stageFreezeSupported),
        orderControls: current(_orderControlsByOrderId),
        stageOrderControls: _stageOrderControls
            .where((control) => currentIds.contains(control.orderId))
            .toList(growable: false),
        earlyClosingOrderIds: _earlyClosingOrderIds.intersection(currentIds),
        queueActionControls: {
          for (final e in _queueActionControlsByApparatus.entries)
            e.key: current(e.value)
        },
        stageStates: current(_stageStatesByOrderId),
        orderStatuses: current(_orderStatusesByOrderId),
        orderCustomers: current(_customerByMapId),
        maps: _orders.where((o) => currentIds.contains(o.map.id)).toList(),
        revision: currentRevision,
        epoch: snapshots.last.epoch,
      );
    }
    final activePages = [
      for (final w in _adminModuleWindows(_module)) ...w.pages
    ];
    if (activePages.isNotEmpty && activePages.every((p) => p.isList)) {
      final first = activePages.first;
      _lastAppliedSnapshotEpoch = first.epoch;
      _lastAppliedSnapshotRevision =
          activePages.map((p) => p.revision!).reduce(min);
      _canonicalQueueSnapshot = null;
      _sheetQueueSnapshot.value = null;
    }
    _queueSnapshotNeedsReconcile = _sequenceNeedsSnapshot.isNotEmpty ||
        _adminSequenceAcks.isNotEmpty ||
        !_adminActiveWindowVersionsMatch() ||
        _adminModuleWindows(_module).any((window) => !window.loaded || window.dirty || window.awaitingLive);
    _resumeSequenceMoves();
  }

  Future<void> _loadAdminPageMetrics(
      AdminProductionOrderPage page, String account) async {
    if (page.isList) return;
    for (final order in page.snapshot?.maps ?? <ProductionMapSaved>[]) {
      final id = order.map.id;
      final template = page.calculationTemplates[id];
      final templates = [if (template != null) template];
      final signature =
          jsonEncode([order.map.toJson(), template?.toJson()]).hashCode;
      if (_adminMetricSignatures[id] == signature) continue;
      _adminMetricSignatures[id] = signature;
      final kg = productionOrderKg(order.map, templates);
      final base = await loadProductionOrderBaseLength(order.map, templates);
      if (!mounted ||
          account != _adminPageAccount ||
          _adminMetricSignatures[id] != signature) {
        return;
      }
      _updateScreenState(() {
        if (kg != null) _orderKgByMapId = {..._orderKgByMapId, id: kg};
        if (base != null) {
          _baseMetrajByMapId = {..._baseMetrajByMapId, id: base};
        }
      });
    }
  }

  List<ProductionMapSaved> _adminSequenceOrders(AdminApparatus apparatus) {
    final window = _adminWindow('sequence', apparatus: apparatus.id);
    final orders = window.orders;
    if (_queuePoliciesByApparatus[apparatus.id]?.policy ==
        ApparatusQueuePolicy.freePick) {
      return orders;
    }
    return _applyApparatusOrderSequence(
        orders: orders,
        sequence: _projectSequenceMoves(
            apparatus.id,
            _sequenceByApparatus[apparatus.id] ??
                orders.map((o) => o.map.id).toList()));
  }

  void _adminSearchChanged(String value) {
    _adminSearchDebounce?.cancel();
    _adminSearchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final query = String.fromCharCodes(value.trim().runes.take(120));
      if (query == _adminPageSearch) return;
      _updateScreenState(() {
        _adminPageSearch = query;
        _selectedMoveOrderIds.clear();
        _rebuildAdminPageState();
      });
      unawaited(_ensureAdminModule(_module));
    });
  }

  Widget _wrapAdminModule(_OpenedOrderModule module, Widget child) {
    if (!_adminPaging || module == _OpenedOrderModule.move) return child;
    final windows = _adminModuleWindows(module);
    final report = widget.report;
    if (report != null && windows.isNotEmpty) {
      final window = windows.single;
      // A filter can hide a whole page. Keep reading the same validated
      // cursor until there is something to scroll or the window is complete.
      if (window.cursor != null && window.inFlight == null &&
          window.error == null && (report.matchingIds?.isNotEmpty ?? true)) {
        final cursor = window.cursor;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || widget.report != report || window.cursor != cursor ||
              window.inFlight != null || window.error != null ||
              !report.scroll.hasClients) {
            return;
          }
          if (report.scroll.position.maxScrollExtent == 0) {
            unawaited(_loadAdminWindow(window, append: true));
          }
        });
      }
    }
    return windows.isEmpty ? child : _adminWindowWidget(windows.single, child);
  }

  Widget _wrapAdminMovePane(bool top, Widget child) {
    if (!_adminPaging) return child;
    final windows = _adminModuleWindows(_OpenedOrderModule.move);
    return windows.length != 2
        ? child
        : _adminWindowWidget(windows[top ? 0 : 1], child);
  }

  Widget _adminWindowWidget(_AdminOrderWindow window, Widget child) =>
      _AdminOrderPageViewport(
        key: ValueKey(window),
        window: window,
        loadingHeader: widget.report?.filterSliver,
        child: child,
        onMore: () => unawaited(_loadAdminWindow(window, append: true)),
        onRetry: () => unawaited(_loadAdminWindow(window, force: true)),
      );
}

/// Layout notifications and offscreen tabs never start pagination. Only user
/// scrolling requests the next bounded page.
class _AdminOrderPageViewport extends StatefulWidget {
  const _AdminOrderPageViewport(
      {super.key,
      required this.window,
      this.loadingHeader,
      required this.child,
      required this.onMore,
      required this.onRetry});
  final _AdminOrderWindow window;
  final Widget? loadingHeader;
  final Widget child;
  final VoidCallback onMore;
  final VoidCallback onRetry;
  @override
  State<_AdminOrderPageViewport> createState() =>
      _AdminOrderPageViewportState();
}

class _AdminOrderPageViewportState extends State<_AdminOrderPageViewport> {
  bool _userScrolling = false;
  @override
  Widget build(BuildContext context) {
    final window = widget.window;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis != Axis.vertical) return false;
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          _userScrolling = true;
        }
        if (notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle) {
          _userScrolling = true;
        }
        if (_userScrolling &&
            notification is ScrollUpdateNotification &&
            notification.metrics.extentAfter < 400 &&
            window.inFlight == null &&
            window.error == null &&
            window.cursor != null) {
          // One fetch per gesture; a rebuild must not drain the remaining list.
          _userScrolling = false;
          widget.onMore();
        }
        if (notification is ScrollEndNotification) _userScrolling = false;
        return false;
      },
      child: Column(children: [
        Expanded(
            child: !window.loaded
                ? widget.loadingHeader == null
                    ? const SizedBox.expand()
                    : CustomScrollView(slivers: [widget.loadingHeader!])
                : PageStorage(
                    bucket: window.storage,
                    child: KeyedSubtree(
                        key: const PageStorageKey('admin-order-window'),
                        child: widget.child))),
        if (window.error != null)
          ListTile(
              dense: true,
              title: Text(window.error!),
              trailing: IconButton(
                  onPressed: widget.onRetry, icon: const Icon(Icons.refresh))),
      ]),
    );
  }
}
