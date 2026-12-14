part of '../production_orders_screen.dart';

extension _AdminProductionMapOrdersLiveState
    on _ProductionOrdersScreenState {
  void _scheduleWorkerRecovery() {
    if (!_workerRetryAllowed) {
      _workerRecoveryTimer?.cancel();
      _workerRecoveryTimer = null;
      return;
    }
    if (!widget.workerMode || !mounted || !_workerForeground ||
        _workerRecoveryTimer != null || (_workerLiveHealthy && _workerCatalogReady)) {
      return;
    }
    _workerRecoveryTimer = Timer(const Duration(seconds: 2), () {
      _workerRecoveryTimer = null;
      if (_workerLiveHealthy) {
        unawaited(_refreshApparatusCatalog());
      } else {
        unawaited(_restartWorkerLiveStream());
      }
    });
  }

  void _clearOrdersLoadError() {
    if (!_workerCatalogReady) return;
    _workerRecoveryTimer?.cancel();
    _workerRecoveryTimer = null;
    _workerRetryAllowed = true;
    _loading = false;
    _loadError = null;
    _queueSnapshotContractError = false;
    _queueSnapshotErrorMessage = null;
    _reconnectingOrderReads.removeAll({
      _OrdersReadSection.initial,
      _OrdersReadSection.queue,
    });
    if (_reconnectingOrderReads.isNotEmpty) _scheduleWorkerRecovery();
  }

  void _markOrdersReadConnectionError(_OrdersReadSection section, Object error) {
    final retryable = error is TimeoutException || error is http.ClientException ||
        (error is MobileApiException &&
            (error.statusCode == 408 || error.statusCode == 429 ||
                (error.statusCode ?? 0) >= 500));
    if (retryable) {
      _reconnectingOrderReads.add(section);
    } else {
      _reconnectingOrderReads.remove(section);
    }
  }

  bool _canRetryWorkerRead(Object error) => error is! MobileApiException ||
      (error.statusCode != 401 && error.statusCode != 403 &&
          error.code != 'unauthorized' && error.code != 'forbidden' &&
          error.code != 'production_map_snapshot_contract_invalid');

  String _workerReadErrorText(Object error) => _canRetryWorkerRead(error)
      ? context.l10n.productionText('worker.connection.reconnecting')
      : error is MobileApiException
          ? error.message
          : context.l10n.productionText('worker.error.sync');

  Future<AdminApparatusQueueSnapshot> _readOrdersSnapshot({bool fresh = false,
      bool waitForChanges = false}) {
    return widget.queueSnapshotLoader?.call() ??
        MobileApi.instance.adminProductionMapQueueSnapshot(fresh: fresh,
          workerScope: widget.workerMode,
          queueLimit: widget.workerMode ? _workerQueueLimit : null,
          queueSearch: widget.workerMode ? _workerServerSearch : '',
          since: _canonicalQueueSnapshot,
          waitForChanges: waitForChanges);
  }

  Future<List<AdminApparatus>> _readOrdersApparatus() =>
      widget.apparatusLoader?.call() ?? MobileApi.instance.adminApparatus(limit: 200);

  Future<void> _restartWorkerLiveStream() async {
    if (!_workerRetryAllowed) return;
    final generation = _liveStreamGeneration;
    if (widget.liveEventsLoader == null &&
        await TestModeController.instance.isEnabled()) {
      return;
    }
    if (!mounted || !_workerForeground || generation != _liveStreamGeneration) return;
    _stopWorkerLiveStream();
    unawaited(_runWorkerLiveStream(_liveStreamGeneration));
  }

  void _rememberSnapshotVersion(AdminApparatusQueueSnapshot snapshot) {
    _snapshotReadScope = currentSessionReadScope();
    if (snapshot.epoch.isNotEmpty && snapshot.epoch != _lastAppliedSnapshotEpoch) {
      if (_lastAppliedSnapshotEpoch.isNotEmpty) {
        _retiredSnapshotEpochs.add(_lastAppliedSnapshotEpoch);
      }
      _lastAppliedSnapshotEpoch = snapshot.epoch;
    }
    _lastAppliedSnapshotRevision = snapshot.revision;
  }

  bool _snapshotBehindSequenceMoves(AdminApparatusQueueSnapshot snapshot) {
    if (snapshot.epoch != _lastAppliedSnapshotEpoch) return false;
    return snapshot.sequenceRevisions.entries.any((entry) =>
        entry.value < (_sequenceRevisions[entry.key] ?? 0));
  }

  Future<void> _startWorkerLive() async {
    final windowGeneration = _workerQueueWindowGeneration;
    // Drop the previous provider's stream before awaiting any REST request.
    _stopWorkerLiveStream();
    final generation = _liveStreamGeneration;
    final restored = _workerWarmEligible
        ? await _restoreWorkerWarmQueue()
        : await _restoreCanonicalQueueCache();
    if (!mounted || !_workerForeground || generation != _liveStreamGeneration ||
        windowGeneration != _workerQueueWindowGeneration) {
      return;
    }
    if (restored) {
      // Publish disk rows first; the stream proves their cursor or requests
      // the existing bounded HTTP reconciliation on a replay gap.
      await _restartWorkerLiveStream();
      return;
    }
    // REST has bounded requests and a visible error state. Never leave the
    // first frame dependent on an unbounded/silent WebSocket handshake.
    await _refreshCanonicalInitial();
    if (!mounted || !_workerForeground || generation != _liveStreamGeneration ||
        windowGeneration != _workerQueueWindowGeneration) {
      return;
    }
    if (_canonicalQueueSnapshot is! AdminProductionMapLiveSnapshot) {
      unawaited(_refreshWorkerCompletedOrders());
      unawaited(_refreshWorkerCompletionRequestDecisions());
    }
    await _restartWorkerLiveStream();
  }

  Future<bool> _refreshWorkerAssignments() async {
    if (!widget.workerMode || widget.queueSnapshotLoader != null ||
        AppSession.instance.isTestModeSession || _workerAssignmentRefreshInFlight ||
        AppSession.instance.profile?.role.isApparatusOperator != true) {
      return false;
    }
    _workerAssignmentRefreshInFlight = true;
    final previousScope = currentSessionReadScope();
    try {
      await MobileApi.instance.profile(onlyWhenApparatusChanged: true);
      if (!mounted || previousScope == currentSessionReadScope()) return false;
      _workerQrTabRevision++;
      _recreateWorkerTabController(_apparatus);
      _queueSnapshotNeedsReconcile = true;
      _sheetQueueSnapshot.value = null;
      _applyStateChange(() {});
      return true;
    } catch (_) {
      return false;
    } finally {
      _workerAssignmentRefreshInFlight = false;
    }
  }

  Future<void> _resumeWorkerLive() async {
    if (await _refreshWorkerAssignments()) {
      if (mounted && _workerForeground) await _startWorkerLive();
      return;
    }
    if (!mounted || !_workerForeground) return;
    final snapshot = _canonicalQueueSnapshot;
    if (_liveRecoverySupported && _workerCatalogReady &&
        _snapshotReadScope == currentSessionReadScope() &&
        snapshot != null && snapshot.epoch.isNotEmpty &&
        snapshot.scope.isNotEmpty && snapshot.revision != null) {
      // Keep rows while the stream proves continuity. Action sheets remain
      // fail-closed until recovery or a canonical snapshot confirms the state.
      _queueSnapshotNeedsReconcile = true;
      _sheetQueueSnapshot.value = null;
      await _restartWorkerLiveStream();
      return;
    }
    await _startWorkerLive();
  }

  Future<void> _startAdminLive() async {
    final restored = await _restoreCanonicalQueueCache();
    if (!mounted) return;
    if (restored) {
      _stopWorkerLiveStream();
      unawaited(_runWorkerLiveStream(_liveStreamGeneration));
      return;
    }
    if (!_adminPaging && _liveRecoverySupported && _workerCatalogReady &&
        _snapshotReadScope == currentSessionReadScope() &&
        _canonicalQueueSnapshot?.revision != null &&
        (_canonicalQueueSnapshot?.epoch.isNotEmpty ?? false)) {
      _updateScreenState(() => _queueSnapshotNeedsReconcile = true);
      _stopWorkerLiveStream();
      unawaited(_runWorkerLiveStream(_liveStreamGeneration));
      return;
    }
    if (_adminPaging && widget.orderPageLoader == null &&
        await TestModeController.instance.isEnabled()) {
      // The offline demo retains its in-memory queue fixture.
      _adminPaging = false;
      unawaited(_refreshPendingOrders());
      unawaited(_restoreSavedSequenceApparatusPreference());
    }
    await _refreshLive(initial: true);
    if (!mounted) {
      return;
    }
    if (_adminPaging) {
      _adminLiveStarted = true;
      _startAdminNotifications();
      await _restartAdminPagedLive();
      return;
    }
    if (_adminPaging && !_adminForeground) return;
    if ((_adminPaging || widget.liveEventsLoader == null) &&
        await TestModeController.instance.isEnabled()) {
      return;
    }
    _stopWorkerLiveStream();
    _liveStreamGeneration++;
    unawaited(_runWorkerLiveStream(_liveStreamGeneration));
  }

  void _stopWorkerLiveStream() {
    _liveStreamGeneration++;
    _workerLiveHealthy = false;
    _liveReconnectTimer?.cancel();
    final reconnect = _liveReconnectFinished;
    if (reconnect != null && !reconnect.isCompleted) reconnect.complete();
    final finished = _liveStreamFinished;
    if (finished != null && !finished.isCompleted) finished.complete();
    final subscription = _liveStreamSubscription;
    _liveStreamSubscription = null;
    unawaited(subscription?.cancel());
  }

  Future<void> _runWorkerLiveStream(int generation) async {
    while (mounted && generation == _liveStreamGeneration &&
        (widget.workerMode ? _workerForeground : _adminForeground) &&
        (!widget.workerMode || _workerRetryAllowed)) {
      Object? streamError;
      try {
        await _connectWorkerLiveStreamOnce(generation);
      } catch (error) {
        streamError = error;
        if (!mounted || generation != _liveStreamGeneration) {
          return;
        }
        _discardCanonicalCacheOnError(error);
        if (!widget.workerMode && error is MobileApiException &&
            (error.statusCode == 401 || error.statusCode == 403 ||
                const {'forbidden', 'unauthorized', 'permission_denied'}.contains(error.code))) {
          _workerLiveHealthy = false;
          _invalidateQueueSnapshotContract(error.message, retryRead: false);
          return;
        }
        if (_adminPaging && (error is TimeoutException ||
            (error is MobileApiException && const {'order_page_changed', 'production_map_snapshot_contract_invalid'}.contains(error.code)))) {
          _updateScreenState(() {
            for (final window in _adminModuleWindows(_module)) {
              window.invalidation = ++_adminPageInvalidation;
            }
            _queueSnapshotNeedsReconcile = true;
          });
          await _ensureAdminModule(_module);
        }
      }
      if (!mounted || generation != _liveStreamGeneration) {
        return;
      }
      if (_adminPaging) {
        // A closed/failed socket must not strand restored rows behind their
        // validation guard. Reconcile once; confirmed pages skip this on retry.
        if (_adminModuleWindows(_module).any((window) => window.cacheNeedsValidation)) {
          await _ensureAdminModule(_module, refresh: true);
          if (!mounted || generation != _liveStreamGeneration) return;
        }
        if (streamError is MobileApiException &&
            const {'page_live_window_too_large', 'paged_live_required'}.contains(streamError.code)) {
          _adminWindowLiveFallback = true;
          for (final window in _adminWindows.values) {
            window.awaitingLive = false;
          }
          unawaited(_ensureAdminModule(_module));
        }
        _workerLiveHealthy = false;
        _updateScreenState(() => _queueSnapshotNeedsReconcile = true);
        for (final apparatus in _adminSequenceAcks.keys.toList()) {
          _settleAdminSequenceWrite(apparatus);
        }
      }
      _workerLiveHealthy = false;
      if (!_adminPaging && !widget.workerMode) {
        _updateScreenState(() => _queueSnapshotNeedsReconcile = true);
      }
      if (widget.workerMode) {
        _workerLiveHealthy = false;
        final error = streamError ?? const MobileApiException(
          code: 'live_closed', message: 'Live connection closed');
        if (error is MobileApiException &&
            (error.statusCode == 403 || error.code == 'forbidden') &&
            await _refreshWorkerAssignments()) {
          if (mounted && _workerForeground) unawaited(_startWorkerLive());
          return;
        }
        if (!mounted || generation != _liveStreamGeneration) return;
        _workerRetryAllowed = _canRetryWorkerRead(error);
        _invalidateQueueSnapshotContract(_workerReadErrorText(error),
          retryRead: false, reconnecting: _workerRetryAllowed);
        if (!_workerRetryAllowed) return;
      }
      // Spread retries across devices, and cap repeated outages at 30s.
      final baseDelay = liveReconnectDelay(_liveReconnectAttempt);
      final delay = Duration(milliseconds:
          (baseDelay.inMilliseconds * (0.5 + Random().nextDouble() * 0.5)).round());
      _liveReconnectAttempt++;
      final reconnect = Completer<void>();
      _liveReconnectFinished = reconnect;
      _liveReconnectTimer = Timer(delay, reconnect.complete);
      await reconnect.future;
    }
  }

  Future<void> _connectWorkerLiveStreamOnce(int generation) async {
    // Cancellation may wait for a dead native/socket handshake. It must not
    // prevent opening a connection on the newly available network.
    unawaited(_liveStreamSubscription?.cancel());
    if (!mounted || generation != _liveStreamGeneration) return;
    final readScope = currentSessionReadScope();
    if (_adminPaging) {
      // Each new socket subscribes from published pages, including reconnects
      // within the same generation. Do not reuse the old socket's wire chain.
      for (final window in _adminWindows.values) {
        window.sequencePendingPages = null;
      }
    }
    final pageWindows = _adminPaging ? _adminLiveDescriptors() : const <Map<String, Object?>>[];
    final validatingWindows = _adminPaging
        ? _adminModuleWindows(_module).where((window) =>
            window.cacheNeedsValidation &&
            pageWindows.any((page) => page['id'] == window.liveId)).toList()
        : const <_AdminOrderWindow>[];
    var needsWindowValidation = validatingWindows.isNotEmpty;
    final completer = Completer<void>();
    _liveStreamFinished = completer;
    final firstSnapshotTimer = Timer(const Duration(seconds: 10), () {
      if (!completer.isCompleted && (validatingWindows.isEmpty ||
          validatingWindows.any((window) => window.account == _adminPageAccount &&
              _adminModuleWindows(_module).contains(window) &&
              window.cacheNeedsValidation))) {
        completer.completeError(TimeoutException('First production snapshot'));
      }
    });
    var receivedFirstMessage = false;
    late final StreamSubscription<Object> subscription;
    try {
      subscription =
        (widget.liveEventsLoader?.call() ??
            MobileApi.instance.adminProductionMapLiveStream(
              stateDelta: !_adminPaging,
              workerScope: widget.workerMode,
              pageWindows: pageWindows,
              paged: _adminPaging,
              queueLimit: widget.workerMode ? _workerQueueLimit : null,
              queueSearch: widget.workerMode ? _workerServerSearch : '',
              epoch: _lastAppliedSnapshotEpoch,
              revision: _lastAppliedSnapshotRevision,
              scope: _canonicalQueueSnapshot?.scope ?? '',
            )).listen(
      (message) {
        if (!mounted || completer.isCompleted || generation != _liveStreamGeneration ||
            readScope != currentSessionReadScope()) {
          return;
        }
        if (!widget.workerMode && !_adminPaging &&
            message is AdminProductionMapLiveStateReady &&
            !message.recoverySupported && !message.recovered) {
          // Older global HTTP snapshots omit actor-specific history and
          // requests. Their state-ready cursor cannot certify those sections.
          // Require the matching state stream; never mask this with HTTP polling.
          if (!completer.isCompleted) {
            completer.completeError(const MobileApiException(
              code: 'state_delta_upgrade_required',
              message: 'Global state stream requires snapshot parity',
            ));
          }
          return;
        }
        if (_adminPaging &&
            message is! AdminProductionMapPageChange &&
            message is! AdminProductionMapPageWindowMessage &&
            !(message is AdminProductionMapLiveDelta &&
                message.epoch.isNotEmpty && (message.snapshotRevision ?? -1) >= 0)) {
          if (!completer.isCompleted) {
            completer.completeError(const MobileApiException(
                code: 'paged_live_required', message: 'Invalid paged live event'));
          }
          return;
        }
        // Generic page notifications do not certify a restored window. Keep
        // its existing timeout until scoped validation actually completes.
        if (!needsWindowValidation) firstSnapshotTimer.cancel();
        _workerLiveHealthy = true;
        if (!receivedFirstMessage) {
          receivedFirstMessage = true;
          _workerRecoveryTimer?.cancel();
          _workerRecoveryTimer = null;
          // Retry a failed bootstrap catalog once when a real stream connects.
          if (!_adminPaging && !_workerCatalogReady) {
            unawaited(_refreshApparatusCatalog());
          }
        }
        _liveReconnectAttempt = 0;
        if (_adminPaging) {
          if (message is AdminProductionMapPageWindowMessage) {
            _queueAdminWindowLive(message, generation,
                subscribedLength: pageWindows.where((window) => window['id'] == message.window)
                    .firstOrNull?['length'] as int?);
            if (needsWindowValidation) {
              unawaited(_adminWindowEvents.then<void>((_) {
                if (!mounted || completer.isCompleted ||
                    generation != _liveStreamGeneration ||
                    readScope != currentSessionReadScope()) {
                  return;
                }
                final active = _adminModuleWindows(_module);
                if (validatingWindows.every((window) =>
                    active.contains(window) && window.account == _adminPageAccount &&
                    window.loaded && !window.cacheNeedsValidation &&
                    !window.awaitingLive && !window.dirty && window.error == null)) {
                  needsWindowValidation = false;
                  firstSnapshotTimer.cancel();
                }
              }, onError: (Object _, StackTrace __) {}));
            }
          } else {
            _applyAdminPageLive(message);
          }
        } else if (message is AdminProductionMapLiveSnapshot) {
          _applyCanonicalLiveSnapshot(message);
        } else if (message is AdminProductionMapLiveDelta) {
          _applyCanonicalLiveDelta(message);
        } else if (message is AdminProductionMapLiveStateReady) {
          if (message.recovered) _liveRecoverySupported = true;
          if (!message.resync && message.epoch == _lastAppliedSnapshotEpoch &&
              message.revision == _lastAppliedSnapshotRevision &&
              message.scope == _canonicalQueueSnapshot?.scope &&
              (!_queueSnapshotNeedsReconcile ||
                  (message.recovered && _sequenceNeedsSnapshot.isEmpty &&
                      (_pendingQueueActionRevision == null ||
                          (_pendingQueueActionEpoch == message.epoch &&
                              _pendingQueueActionRevision! <= message.revision))))) {
            _canonicalCacheAwaitingValidation = false;
            _queueSnapshotNeedsReconcile = false;
            _updateScreenState(_clearOrdersLoadError);
          } else if (widget.workerMode && message.resync &&
              _canonicalQueueSnapshot?.scope.isNotEmpty == true &&
              message.scope != _canonicalQueueSnapshot?.scope) {
            unawaited(_refreshWorkerAssignments().then((changed) {
              if (!mounted || !_workerForeground) return;
              if (changed) {
                unawaited(_startWorkerLive());
              } else {
                _requestStateReconcile();
              }
            }));
          } else {
            _requestStateReconcile();
          }
        } else if (message is AdminProductionMapLiveStateDelta) {
          _applyCanonicalStateDelta(message);
        }
        if (!_adminPaging && !_queueSnapshotNeedsReconcile) {
          final snapshot = _canonicalQueueSnapshot;
          final revision = snapshot?.revision;
          if (snapshot != null && snapshot.epoch.isNotEmpty && revision != null) {
            ProductionDataRevision.notify(epoch: snapshot.epoch, revision: revision);
          }
        }
      },
      onError: (error, _) {
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      // Auto-cancel can await a dead native handshake before delivering the
      // error. Deliver it now, and cancel without awaiting cleanup below.
      cancelOnError: false,
    );
    } catch (_) {
      firstSnapshotTimer.cancel();
      if (identical(_liveStreamFinished, completer)) _liveStreamFinished = null;
      rethrow;
    }
    _liveStreamSubscription = subscription;
    try {
      await completer.future;
    } finally {
      firstSnapshotTimer.cancel();
      if (identical(_liveStreamSubscription, subscription)) {
        _liveStreamSubscription = null;
      }
      unawaited(subscription.cancel());
      if (identical(_liveStreamFinished, completer)) _liveStreamFinished = null;
    }
  }

  void _applyCanonicalLiveSnapshot(AdminProductionMapLiveSnapshot snapshot) {
    if (_snapshotBehindSequenceMoves(snapshot)) {
      _queueSnapshotNeedsReconcile = true;
      unawaited(_refreshQueueSnapshot());
      return;
    }
    final decision = canonicalSnapshotDecision(
      incomingRevision: snapshot.revision,
      lastAppliedRevision: _lastAppliedSnapshotRevision,
      incomingEpoch: snapshot.epoch,
      lastAppliedEpoch: _lastAppliedSnapshotEpoch,
      retiredEpochs: _retiredSnapshotEpochs,
    );
    if (decision == CanonicalSnapshotDecision.ignoreStale) return;
    _canonicalCacheAwaitingValidation = false;
    if (decision == CanonicalSnapshotDecision.ignoreDuplicate &&
        !_queueSnapshotNeedsReconcile) {
      // REST snapshots do not contain these lists. Seeing the queue revision
      // over REST must not discard the live-only history and notifications.
      _updateScreenState(() {
        _replaceLiveSnapshotExtras(snapshot);
        _clearOrdersLoadError();
      });
      _showNewRejectedCompletionDecisionNotices(snapshot.completionRequestDecisions);
      return;
    }
    final orders = _ordersInQueueSnapshot(snapshot);
    if (decision == CanonicalSnapshotDecision.applyLegacy) {
      // Legacy live payload without `rev`: only rebuild when content
      // actually changed to avoid duplicate rebuilds.
      if (productionOrdersRevision(orders) == productionOrdersRevision(_orders) &&
          !_queueSnapshotChanged(snapshot) && !_queueSnapshotNeedsReconcile) {
        _updateScreenState(() {
          _replaceLiveSnapshotExtras(snapshot);
          _clearOrdersLoadError();
        });
        _showNewRejectedCompletionDecisionNotices(snapshot.completionRequestDecisions);
        return;
      }
    }
    _queueSnapshotGeneration++;
    _queueSnapshotNeedsReconcile = false;
    if (decision != CanonicalSnapshotDecision.applyLegacy) {
      _rememberSnapshotVersion(snapshot);
      _liveReconnectAttempt = 0;
    }
    _updateScreenState(() {
      _orders = orders;
      _replaceQueueSnapshotMaps(snapshot);
      _replaceLiveSnapshotExtras(snapshot);
      _clearOrdersLoadError();
    });
    _showNewRejectedCompletionDecisionNotices(
      snapshot.completionRequestDecisions,
    );
  }

  void _replaceLiveSnapshotExtras(AdminProductionMapLiveSnapshot snapshot) {
    _canonicalCacheHasLiveExtras = true;
    // A delayed REST response must not restore history or requests that a
    // newer live message has already replaced (including an empty list).
    _workerCompletedOrdersGeneration++;
    _completionRequestsGeneration++;
    _completedWorkerOrders = snapshot.completedOrders;
    _workerCompletedHistoryError = false;
    _workerCompletedHistoryErrorMessage = null;
    _completionRequests = snapshot.completionRequests;
    _canonicalCompletionDecisions = snapshot.completionRequestDecisions;
    _completionRequestsErrorMessage = null;
    _reconnectingOrderReads.removeAll({
      _OrdersReadSection.completed,
      _OrdersReadSection.completionRequests,
    });
  }

  void _requestStateReconcile() {
    _queueSnapshotNeedsReconcile = true;
    _invalidateQueueSnapshotContract(
      context.l10n.productionText('worker.connection.reconnecting'), retryRead: false,
      reconnecting: true,
    );
    // Compressed HTTP, single-flight. Never request a full WS frame on a gap.
    unawaited(_refreshQueueSnapshot());
  }

  void _applyCanonicalStateDelta(AdminProductionMapLiveStateDelta delta) {
    if (_retiredSnapshotEpochs.contains(delta.epoch)) return;
    if (delta.epoch == _lastAppliedSnapshotEpoch &&
        delta.revision < (_lastAppliedSnapshotRevision ?? -1)) {
      return;
    }
    final before = _canonicalQueueSnapshot;
    if (before == null || before.epoch != delta.epoch || before.scope != delta.scope ||
        before.revision != delta.baseRevision) {
      // A delayed event covered by a newer REST snapshot is already applied.
      if (delta.epoch == _lastAppliedSnapshotEpoch &&
          delta.revision <= (_lastAppliedSnapshotRevision ?? -1)) {
        return;
      }
      _requestStateReconcile();
      return;
    }
    try {
      final snapshot = delta.applyTo(before);
      if (_snapshotBehindSequenceMoves(snapshot)) {
        _requestStateReconcile();
        return;
      }
      if (delta.patch.isEmpty && _pendingQueueActionRevision == null &&
          !_queueSnapshotNeedsReconcile &&
          !_queueSnapshotContractError && _loadError == null && !_loading) {
        // Recovery can advance a cursor through unrelated changes. Keep it
        // without rebuilding the list or replacing unchanged maps.
        _queueSnapshotGeneration++;
        if (snapshot.isWorkerList) {
          _updateScreenState(() => _replaceQueueSnapshotMaps(snapshot));
        } else {
          _canonicalQueueSnapshot = snapshot;
        }
        _rememberSnapshotVersion(snapshot);
        _sheetQueueSnapshot.value = snapshot;
        _scheduleCanonicalCacheSave();
        return;
      }
      final completed = delta.patch['completed_orders'];
      final requests = delta.patch['completion_requests'];
      final decisions = delta.patch['completion_request_decisions'];
      final nextCompleted = completed == null ? null : (completed as List)
          .map((raw) => AdminCompletedQueueOrder.fromJson((raw as Map).cast<String, dynamic>())).toList();
      final nextRequests = requests == null ? null : (requests as List)
          .map((raw) => AdminCompletionRequestNotification.fromJson((raw as Map).cast<String, dynamic>())).toList();
      final nextDecisions = decisions == null ? null : (decisions as List)
          .map((raw) => AdminCompletionRequestDecisionNotification.fromJson((raw as Map).cast<String, dynamic>())).toList();
      final replaceAll = _queueSnapshotNeedsReconcile;
      _queueSnapshotGeneration++;
      _queueSnapshotNeedsReconcile = false;
      _rememberSnapshotVersion(snapshot);
      _updateScreenState(() {
        if (!identical(snapshot.maps, before.maps) ||
            !identical(snapshot.workerListRows, before.workerListRows)) {
          _orders = _ordersInQueueSnapshot(snapshot);
        }
        _replaceQueueSnapshotMaps(snapshot,
          changedFields: replaceAll ? null : delta.patch.keys.toSet());
        if (nextCompleted != null) {
          _workerCompletedOrdersGeneration++;
          _completedWorkerOrders = nextCompleted;
          _workerCompletedHistoryError = false;
          _workerCompletedHistoryErrorMessage = null;
          _reconnectingOrderReads.remove(_OrdersReadSection.completed);
        }
        if (nextRequests != null) {
          _completionRequestsGeneration++;
          _completionRequests = nextRequests;
          _completionRequestsErrorMessage = null;
          _reconnectingOrderReads.remove(_OrdersReadSection.completionRequests);
        }
        if (nextDecisions != null) _canonicalCompletionDecisions = nextDecisions;
        _clearOrdersLoadError();
      });
      if (nextDecisions != null) _showNewRejectedCompletionDecisionNotices(nextDecisions);
    } catch (_) {
      _requestStateReconcile();
    }
  }

  void _applyCanonicalLiveDelta(AdminProductionMapLiveDelta delta) {
    if (delta.epoch.isNotEmpty && delta.epoch != _lastAppliedSnapshotEpoch) {
      if (!_retiredSnapshotEpochs.contains(delta.epoch)) {
        _requestSequenceReconcile(delta.apparatus);
      }
      return;
    }
    final apparatus = delta.apparatus.trim();
    if (apparatus.isEmpty) return;
    final current = _sequenceRevisions[apparatus];
    if (current != null && delta.revision <= current) return;
    if (current != null && delta.baseRevision > current) {
      unawaited(_recoverLiveDeltaGap(apparatus, current + 1, delta.revision));
      return;
    }
    final next = _sequenceAfterDelta(
      _sequenceByApparatus[apparatus], current, _sequenceVersions[apparatus], delta,
    );
    if (next == null) {
      _requestSequenceReconcile(apparatus);
      return;
    }
    _commitSequenceDelta(apparatus, next, delta.version, delta.revision);
  }

  List<String>? _sequenceAfterDelta(
    List<String>? current,
    int? revision,
    String? version,
    AdminProductionMapLiveDelta delta,
  ) {
    if (current == null || revision == null || delta.baseRevision != revision ||
        delta.revision != revision + 1 || version != delta.baseVersion ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(delta.baseVersion) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(delta.version) || delta.ops.isEmpty) {
      return null;
    }
    final next = List<String>.from(current);
    for (final op in delta.ops) {
      if (op.type != 'move' || !next.remove(op.id) ||
          op.beforeId == op.id || op.afterId == op.id) {
        return null;
      }
      final before = op.beforeId;
      final after = op.afterId;
      if (before != null && !next.contains(before)) return null;
      if (after != null && !next.contains(after)) return null;
      if (before != null && after != null &&
          next.indexOf(before) != next.indexOf(after) + 1) {
        return null;
      }
      final index = before != null ? next.indexOf(before)
          : after != null ? next.indexOf(after) + 1 : 0;
      next.insert(index, op.id);
    }
    return next;
  }

  void _commitSequenceDelta(String apparatus, List<String> ids,
      String version, int revision) {
    _queueSnapshotGeneration++;
    _queueSnapshotNeedsReconcile = true;
    _updateScreenState(() {
      _sequenceByApparatus[apparatus] = ids;
      _sequenceVersions[apparatus] = version;
      _sequenceRevisions[apparatus] = revision;
      // Global snapshot revision is updated ONLY by a full snapshot.
    });
    if (widget.workerMode) {
      // Workers do not poll. A changed first order also changes start/action
      // permissions, which are carried by the canonical snapshot, not a move.
      unawaited(_refreshQueueSnapshot());
    }
  }

  Future<void> _recoverLiveDeltaGap(
    String apparatus,
    int fromRev,
    int toRev,
  ) async {
    if (!_sequenceReplayInFlight.add(apparatus)) return;
    final epoch = _lastAppliedSnapshotEpoch;
    final generation = _queueSnapshotGeneration;
    try {
      if (toRev - fromRev >= 200) return;
      final events = await MobileApi.instance.adminProductionMapReplay(
        apparatus: apparatus, fromRev: fromRev, toRev: toRev,
      );
      if (!mounted || epoch != _lastAppliedSnapshotEpoch ||
          generation != _queueSnapshotGeneration) {
        return;
      }
      var ids = _sequenceByApparatus[apparatus];
      var revision = _sequenceRevisions[apparatus];
      var version = _sequenceVersions[apparatus];
      for (final event in events) {
        if (event.apparatus != apparatus || event.epoch != epoch) return;
        ids = _sequenceAfterDelta(ids, revision, version, event);
        if (ids == null) return;
        revision = event.revision;
        version = event.version;
      }
      if (ids != null && version != null && revision == toRev) {
        _commitSequenceDelta(apparatus, ids, version, toRev);
      }
    } catch (_) {
      // Missing history or a changed queue is recovered by a full snapshot.
    } finally {
      _sequenceReplayInFlight.remove(apparatus);
      if (mounted && epoch == _lastAppliedSnapshotEpoch) {
        // Also catch events that arrived while this replay was in flight.
        _requestSequenceReconcile(apparatus);
      }
    }
  }

  Future<void> _refreshLive({bool initial = false}) async {
    if (_liveRefreshInFlight) {
      _liveRefreshQueued = true;
      return;
    }
    _liveRefreshInFlight = true;
    var runInitial = initial;
    try {
      while (mounted) {
        _liveRefreshQueued = false;
        await _refreshLiveBatch(initial: runInitial);
        if (!_liveRefreshQueued) {
          return;
        }
        runInitial = false;
      }
    } finally {
      _liveRefreshInFlight = false;
    }
  }

  Future<void> _refreshLiveBatch({required bool initial}) {
    return widget.workerMode
        ? _refreshWorkerLiveBatch(initial: initial)
        : _refreshAdminLiveBatch(initial: initial);
  }

  Future<void> _refreshWorkerLiveBatch({required bool initial}) async {
    if (initial) {
      // Canonical cold load: one atomic snapshot+apparatus apply, no partial UI.
      await _refreshCanonicalInitial();
      await _refreshWorkerCompletedOrders();
      await _refreshWorkerCompletionRequestDecisions();
      return;
    }
    // Background refresh: orders only via the revisioned snapshot authority
    // (avoids REST/live race). Apparatus catalog refreshes separately.
    // Legacy backends without `rev` still need the old maps endpoint.
    await Future.wait([
      _refreshQueueSnapshot(),
      _refreshApparatusCatalog(),
    ]);
    if (_lastAppliedSnapshotRevision == null) {
      await _refreshMapsAndApparatus();
    }
    await _refreshWorkerCompletedOrders();
    await _refreshWorkerCompletionRequestDecisions();
  }

  Future<void> _refreshAdminLiveBatch({required bool initial}) async {
    if (_adminPaging) {
      await (initial ? _startAdminPaging() : _refreshAdminPagedView());
      return;
    }
    if (widget.supplyViewerMode) {
      if (initial) {
        await Future.wait([
          _refreshCanonicalInitial(),
          _refreshTayyorlovOrderFilter(),
        ]);
        return;
      }
      await Future.wait([
        _refreshQueueSnapshot(),
        _refreshApparatusCatalog(),
        _refreshTayyorlovOrderFilter(),
      ]);
      if (_lastAppliedSnapshotRevision == null) {
        await _refreshMapsAndApparatus();
      }
      return;
    }
    if (initial) {
      await _refreshCanonicalInitial();
      await Future.wait([
        _refreshCompletionRequests(),
        _refreshClosedOrders(),
        _refreshWorkflowAudit(force: true),
      ]);
      return;
    }
    await Future.wait([
      _refreshQueueSnapshot(),
      _refreshApparatusCatalog(),
      _refreshCompletionRequests(),
      _refreshClosedOrders(),
    ]);
    if (_lastAppliedSnapshotRevision == null) {
      await _refreshMapsAndApparatus();
    }
  }

  Future<void> _refreshQueueSnapshot({bool waitForChanges = false}) async {
    if (_adminPaging) {
      await _refreshAdminPagedView();
      return;
    }
    if (_queueSnapshotRefreshInFlight) {
      if (!waitForChanges) _queueSnapshotRefreshQueued = true;
      return;
    }
    _queueSnapshotRefreshInFlight = true;
    final readScope = currentSessionReadScope();
    final requestGeneration = ++_queueSnapshotGeneration;
    try {
      final queueSnapshot = await _readOrdersSnapshot(
        fresh: _queueSnapshotNeedsReconcile && !_canonicalCacheAwaitingValidation,
        waitForChanges: waitForChanges);
      if (!mounted || readScope != currentSessionReadScope() ||
          requestGeneration != _queueSnapshotGeneration) {
        return;
      }
      // Revision guard: stale/duplicate REST snapshots must not rewrite UI.
      final decision = canonicalSnapshotDecision(
        incomingRevision: queueSnapshot.revision,
        lastAppliedRevision: _lastAppliedSnapshotRevision,
        incomingEpoch: queueSnapshot.epoch,
        lastAppliedEpoch: _lastAppliedSnapshotEpoch,
        retiredEpochs: _retiredSnapshotEpochs,
      );
      if (decision == CanonicalSnapshotDecision.ignoreStale ||
          _snapshotBehindSequenceMoves(queueSnapshot)) {
        return;
      }
      _canonicalCacheAwaitingValidation = false;
      if (decision == CanonicalSnapshotDecision.ignoreDuplicate &&
          !_queueSnapshotNeedsReconcile) {
        _canonicalCacheHasLiveExtras = queueSnapshot is AdminProductionMapLiveSnapshot;
        // Successful fetch still clears a previous transient warning.
        if (_queueSnapshotContractError || _loadError != null || _loading ||
            (queueSnapshot is AdminProductionMapLiveSnapshot &&
                !identical(queueSnapshot, _canonicalQueueSnapshot))) {
          _updateScreenState(() {
            if (queueSnapshot is AdminProductionMapLiveSnapshot) {
              _replaceLiveSnapshotExtras(queueSnapshot);
            }
            _clearOrdersLoadError();
          });
          if (queueSnapshot is AdminProductionMapLiveSnapshot) {
            _showNewRejectedCompletionDecisionNotices(queueSnapshot.completionRequestDecisions);
          }
        }
        return;
      }
      if (decision == CanonicalSnapshotDecision.apply ||
          decision == CanonicalSnapshotDecision.ignoreDuplicate) {
        _canonicalCacheHasLiveExtras = queueSnapshot is AdminProductionMapLiveSnapshot;
        _queueSnapshotNeedsReconcile = false;
        // New canonical revision: apply atomically, including orders when
        // the snapshot bundles maps (new backend).
        _rememberSnapshotVersion(queueSnapshot);
        _liveReconnectAttempt = 0;
        final hasMaps = queueSnapshot.maps.isNotEmpty || queueSnapshot.epoch.isNotEmpty;
        final nextOrders =
            hasMaps ? _ordersInQueueSnapshot(queueSnapshot) : null;
        _updateScreenState(() {
          if (nextOrders != null) {
            _orders = nextOrders;
          }
          _replaceQueueSnapshotMaps(queueSnapshot);
          if (queueSnapshot is AdminProductionMapLiveSnapshot) {
            _replaceLiveSnapshotExtras(queueSnapshot);
          }
          _clearOrdersLoadError();
        });
        if (queueSnapshot is AdminProductionMapLiveSnapshot) {
          _showNewRejectedCompletionDecisionNotices(queueSnapshot.completionRequestDecisions);
        }
        return;
      }
      // Legacy (no rev): fall back to content comparison to avoid rebuilds.
      if (!_queueSnapshotChanged(queueSnapshot) && !_queueSnapshotNeedsReconcile) {
        if (_queueSnapshotContractError || _loadError != null || _loading) {
          _updateScreenState(_clearOrdersLoadError);
        }
        return;
      }
      _queueSnapshotNeedsReconcile = false;
      _updateScreenState(() {
        _replaceQueueSnapshotMaps(queueSnapshot);
        _clearOrdersLoadError();
      });
    } catch (error) {
      if (mounted && requestGeneration == _queueSnapshotGeneration) {
        if (error is MobileApiException && error.statusCode == 403 &&
            await _refreshWorkerAssignments()) {
          if (mounted && _workerForeground) unawaited(_startWorkerLive());
          return;
        }
        if (!mounted || requestGeneration != _queueSnapshotGeneration) return;
        _discardCanonicalCacheOnError(error);
        if (widget.workerMode) _workerRetryAllowed = _canRetryWorkerRead(error);
        _invalidateQueueSnapshotContract(
          widget.workerMode ? _workerReadErrorText(error) : error is MobileApiException
              ? error.message
              : context.l10n.productionText('worker.error.sync'),
          retryRead: !waitForChanges,
          reconnecting: _canRetryWorkerRead(error),
        );
      }
      return;
    } finally {
      _queueSnapshotRefreshInFlight = false;
      if (_queueSnapshotRefreshQueued && mounted) {
        _queueSnapshotRefreshQueued = false;
        unawaited(_refreshQueueSnapshot());
      }
    }
  }

  void _invalidateQueueSnapshotContract(String message, {
    bool retryRead = true,
    bool reconnecting = false,
  }) {
    _queueSnapshotGeneration++;
    if (!mounted) {
      return;
    }
    if (_adminPaging) {
      ProductionOrderPageCache.instance.invalidate(_adminCacheVisit);
    }
    if (_queueSnapshotContractError && !_loading &&
        _queueSnapshotErrorMessage == message &&
        _reconnectingOrderReads.contains(_OrdersReadSection.queue) == reconnecting) {
      if (retryRead) _scheduleWorkerRecovery();
      return;
    }
    // Keep the last good list while a fresh canonical snapshot reconnects.
    _updateScreenState(() {
      _queueSnapshotContractError = true;
      _queueSnapshotErrorMessage = message;
      if (reconnecting) {
        _reconnectingOrderReads.add(_OrdersReadSection.queue);
      } else {
        _reconnectingOrderReads.remove(_OrdersReadSection.queue);
      }
      _loading = false;
    });
    if (retryRead) _scheduleWorkerRecovery();
  }

  bool _queueSnapshotChanged(AdminApparatusQueueSnapshot snapshot) {
    final positions = _canonicalQueueSnapshot?.sequencePositionsByApparatus ?? const <String, Map<String, int>>{};
    if (positions.length != snapshot.sequencePositionsByApparatus.length ||
        snapshot.sequencePositionsByApparatus.entries.any(
            (entry) => !mapEquals(positions[entry.key], entry.value))) {
      return true;
    }
    if (jsonEncode([for (final control in _stageOrderControls) control.payload]) !=
        jsonEncode([for (final control in snapshot.stageOrderControls) control.payload])) {
      return true;
    }
    if (_canonicalQueueSnapshot?.stageFreezeSupported != snapshot.stageFreezeSupported) {
      return true;
    }
    if (!mapEquals(_sequenceVersions, snapshot.sequenceVersions)) return true;
    if (!mapEquals(_sequenceRevisions, snapshot.sequenceRevisions)) return true;
    if (!setEquals(_earlyClosingOrderIds, snapshot.earlyClosingOrderIds)) return true;
    if (_sequenceByApparatus.length != snapshot.sequences.length ||
        _visibleOrderIdsByApparatus.length != snapshot.visibleOrderIds.length ||
        _queueStatesByApparatus.length != snapshot.queueStates.length ||
        _stageStatesByOrderId.length != snapshot.stageStates.length ||
        _queuePoliciesByApparatus.length != snapshot.queuePolicies.length ||
        _queueActionControlsByApparatus.length !=
            snapshot.queueActionControls.length ||
        _orderControlsByOrderId.length != snapshot.orderControls.length ||
        _customerByMapId.length != snapshot.orderCustomers.length ||
        _orderStatusesByOrderId.length != snapshot.orderStatuses.length ||
        _frozenOrdersByApparatus.length !=
            snapshot.frozenOrdersByApparatus.length) {
      return true;
    }
    for (final entry in snapshot.sequences.entries) {
      final current = _sequenceByApparatus[entry.key];
      if (!listEquals(current, entry.value)) {
        return true;
      }
    }
    for (final entry in snapshot.visibleOrderIds.entries) {
      final current = _visibleOrderIdsByApparatus[entry.key];
      if (!listEquals(current, entry.value)) {
        return true;
      }
    }
    for (final entry in snapshot.queueStates.entries) {
      final current = _queueStatesByApparatus[entry.key];
      if (!mapEquals(current, entry.value)) {
        return true;
      }
    }
    for (final entry in snapshot.stageStates.entries) {
      final current = _stageStatesByOrderId[entry.key];
      if (!mapEquals(current, entry.value)) {
        return true;
      }
    }
    for (final entry in snapshot.queuePolicies.entries) {
      final current = _queuePoliciesByApparatus[entry.key];
      if (current == null ||
          current.policy != entry.value.policy ||
          current.locked != entry.value.locked) {
        return true;
      }
    }
    for (final entry in snapshot.queueActionControls.entries) {
      final current = _queueActionControlsByApparatus[entry.key];
      if (current == null || !_queueActionControlsEqual(current, entry.value)) {
        return true;
      }
    }
    for (final entry in snapshot.orderControls.entries) {
      if (_orderControlsByOrderId[entry.key] != entry.value) {
        return true;
      }
    }
    for (final entry in snapshot.orderCustomers.entries) {
      if (_customerByMapId[entry.key] != entry.value) {
        return true;
      }
    }
    for (final entry in snapshot.orderStatuses.entries) {
      final current = _orderStatusesByOrderId[entry.key];
      if (current == null ||
          current.lifecycleStatus != entry.value.lifecycleStatus ||
          current.orderStatus != entry.value.orderStatus ||
          current.completedWithIssueCount !=
              entry.value.completedWithIssueCount) {
        return true;
      }
    }
    for (final entry in snapshot.frozenOrdersByApparatus.entries) {
      final current = _frozenOrdersByApparatus[entry.key];
      if (current == null || !_frozenOrdersEqual(current, entry.value)) {
        return true;
      }
    }
    return false;
  }

  void _replaceQueueSnapshotMaps(AdminApparatusQueueSnapshot snapshot,
      {Set<String>? changedFields}) {
    // ACK overlays can touch fields absent from this delta. Once its cursor
    // is covered, restore every UI field from the canonical model in memory.
    if (_pendingQueueActionRevision != null &&
        snapshot.epoch == _pendingQueueActionEpoch &&
        (snapshot.revision ?? -1) >= _pendingQueueActionRevision!) {
      changedFields = null;
    }
    _canonicalQueueSnapshot = snapshot;
    if (widget.workerMode) _recreateWorkerTabController(_apparatus);
    bool changed(String field) => snapshot.isWorkerList ||
        changedFields == null || changedFields.contains(field);
    // Queue/live updates also invalidate the separately loaded archive when
    // an order closes (including the worker finishing a pending early close).
    Map<String, String> closedLifecycles(
      Map<String, AdminProductionOrderStatusDetail> statuses,
    ) => {
      for (final entry in statuses.entries)
        if (const {'production_completed', 'closed', 'cancelled'}
            .contains(entry.value.lifecycleStatus))
          entry.key: entry.value.lifecycleStatus,
    };
    final refreshClosed = !widget.workerMode && !widget.supplyViewerMode &&
        !_loading && !mapEquals(
          closedLifecycles(_orderStatusesByOrderId),
          closedLifecycles(snapshot.orderStatuses),
        );
    if (changed('sequences')) {
      _sequenceByApparatus
      ..clear()
      ..addAll(snapshot.sequences);
    }
    if (changed('sequence_versions')) {
      _sequenceVersions
      ..clear()
      ..addAll(snapshot.sequenceVersions);
    }
    if (changed('sequence_revisions')) {
      _sequenceRevisions
      ..clear()
      ..addAll(snapshot.sequenceRevisions);
    }
    if (changed('sequences') || changed('sequence_versions') || changed('sequence_revisions')) {
      _sequenceNeedsSnapshot.clear();
      _resumeSequenceMoves();
    }
    if (changed('visible_order_ids')) {
      _visibleOrderIdsByApparatus
      ..clear()
      ..addAll(snapshot.visibleOrderIds);
    }
    if (changed('queue_states')) {
      _queueStatesByApparatus
      ..clear()
      ..addAll(snapshot.queueStates);
    }
    if (changed('stage_states')) {
      _stageStatesByOrderId
      ..clear()
      ..addAll(snapshot.stageStates);
    }
    if (changed('queue_policies')) {
      _queuePoliciesByApparatus
      ..clear()
      ..addAll(snapshot.queuePolicies);
    }
    if (changed('queue_action_controls')) {
      _queueActionControlsByApparatus
      ..clear()
      ..addAll(snapshot.queueActionControls);
    }
    if (changed('queue_action_controls')) {
      _workActivityByApparatus
      ..clear()
      ..addAll({
        for (final apparatus in snapshot.queueActionControls.entries)
          apparatus.key: {
            for (final order in apparatus.value.entries)
              if (order.value.workActivity != null)
                order.key: order.value.workActivity!,
          },
      });
    }
    if (changed('frozen_orders_by_apparatus')) {
      _frozenOrdersByApparatus
      ..clear()
      ..addAll(snapshot.frozenOrdersByApparatus);
    }
    if (changed('stage_order_controls')) {
      _stageOrderControls
        ..clear()
        ..addAll(snapshot.stageOrderControls);
    }
    if (changed('order_controls')) {
      _orderControlsByOrderId
      ..clear()
      ..addAll(snapshot.orderControls);
    }
    if (changed('order_controls')) {
      _earlyClosingOrderIds
      ..clear()
      ..addAll(snapshot.earlyClosingOrderIds);
    }
    if (changed('order_customers')) _customerByMapId = {...snapshot.orderCustomers};
    if (changed('order_statuses')) {
      _orderStatusesByOrderId
      ..clear()
      ..addAll(snapshot.orderStatuses);
    }
    if (refreshClosed) unawaited(_refreshClosedOrders());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_showPendingStageAstatkaPrompt());
    });
  }

  Future<void> _showPendingStageAstatkaPrompt() async {
    if (!widget.workerMode || !_workerForeground || _stageAstatkaPromptOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (_canonicalQueueSnapshot?.isWorkerList == true) {
      await _showCompactStageAstatkaPrompt();
      return;
    }
    for (final apparatus in _apparatus) {
      if (!isAssignedWatchApparatus(apparatus, assignedApparatus:
          AppSession.instance.profile?.assignedApparatus ?? const <String>[])) {
        continue;
      }
      for (final order in _orders) {
        final id = order.map.id.trim();
        final work = _queueActionControlsByApparatus[apparatus.id]?[id]?.stageWork;
        if (work == null || !work.needsReportPrompt ||
            _isWorkerOrderFrozen(id)) {
          continue;
        }
        final key = '$id:${apparatus.id}:${work.reportSessionId}';
        if (!_shownStageAstatkaSessions.add(key)) continue;
        _stageAstatkaPromptOpen = true;
        try {
          final l10n = context.l10n;
          final confirmed = await showM3ConfirmDialog(context: context,
            title: l10n.productionText('worker.stage.astatka.title'),
            message: l10n.productionText('worker.stage.astatka.upstream_closed', values: {
              'source': work.upstreamTitle, 'target': apparatus.name, 'order': order.map.title,
            }),
            cancelLabel: l10n.productionText('worker.stage.astatka.later'),
            confirmLabel: l10n.productionText('worker.stage.astatka.submit')) ?? false;
          if (!mounted) return;
          // Revalidate the live contract after the dialog; another worker or
          // device may have already submitted the report in the meantime.
          final current = _queueActionControlsByApparatus[apparatus.id]?[id]?.stageWork;
          if (confirmed && current?.needsReportPrompt == true && current?.reportSessionId == work.reportSessionId) {
            _showWatchOrderDetail(apparatus: apparatus, order: order, startAstatkaOnOpen: true);
          }
        } finally { _stageAstatkaPromptOpen = false; }
        return;
      }
    }
  }

  Future<void> _refreshWorkerCompletedOrders() async {
    if (!widget.workerMode) {
      return;
    }
    if (_workerQueueLimit == WorkerQueueLimitStore.allLimit &&
        _canonicalQueueSnapshot is AdminProductionMapLiveSnapshot) {
      // The legacy history endpoint is capped. Keep the all-orders view on
      // the same revisioned snapshot as its maps and live updates.
      await _refreshQueueSnapshot();
      return;
    }
    final generation = ++_workerCompletedOrdersGeneration;
    try {
      final completed = await loadCompletedProductionOrders();
      if (!mounted || generation != _workerCompletedOrdersGeneration) {
        return;
      }
      _updateScreenState(() {
        _completedWorkerOrders = completed;
        _workerCompletedHistoryError = false;
        _workerCompletedHistoryErrorMessage = null;
        _reconnectingOrderReads.remove(_OrdersReadSection.completed);
      });
    } catch (error) {
      if (!mounted || generation != _workerCompletedOrdersGeneration) {
        return;
      }
      _updateScreenState(() {
        _workerCompletedHistoryError = true;
        _markOrdersReadConnectionError(_OrdersReadSection.completed, error);
        _workerCompletedHistoryErrorMessage = error is MobileApiException
            ? error.message
            : context.l10n.productionText('worker.error.sync');
      });
      if (_reconnectingOrderReads.contains(_OrdersReadSection.completed)) {
        _scheduleWorkerRecovery();
      }
    }
  }

  Future<void> _refreshWorkerCompletionRequestDecisions() async {
    if (!widget.workerMode) {
      return;
    }
    try {
      final decisions = await MobileApi.instance
          .adminProductionMapCompletionRequestDecisions();
      if (!mounted) {
        return;
      }
      _showNewRejectedCompletionDecisionNotices(decisions);
    } catch (_) {
      return;
    }
  }

  void _showNewRejectedCompletionDecisionNotices(
    List<AdminCompletionRequestDecisionNotification> decisions,
  ) {
    if (!widget.workerMode) {
      return;
    }
    final newRejectedDecisions = newRejectedCompletionRequestDecisions(
      decisions: decisions,
      shownDecisionIds: _shownCompletionDecisionIds,
    );
    for (final decision in newRejectedDecisions) {
      _shownCompletionDecisionIds.add(decision.eventId.trim());
      showTopNotice(
        context,
        _completionRejectedNoticeText(decision),
        icon: Icons.warning_amber_rounded,
        tone: TopNoticeTone.error,
      );
    }
  }

  Future<void> _refreshClosedOrders() {
    if (_adminPaging) return _loadAdminWindow(_adminWindow('closed'));
    if (!mounted || widget.workerMode || widget.supplyViewerMode) {
      return Future.value();
    }
    final pending = _closedOrdersRefresh;
    if (pending != null) {
      _closedOrdersRefreshQueued = true;
      return pending;
    }
    return _closedOrdersRefresh = _refreshClosedOrdersUntilCurrent()
        .whenComplete(() => _closedOrdersRefresh = null);
  }

  Future<void> _refreshClosedOrdersUntilCurrent() async {
    while (mounted) {
      _closedOrdersRefreshQueued = false;
      try {
        final loader = widget.closedOrdersLoader ??
            MobileApi.instance.adminClosedProductionMapOrders;
        final closed = await loader();
        if (!mounted) return;
        // A closure may arrive while the previous archive read is in flight.
        // Discard that old result and read again after the invalidation.
        if (_closedOrdersRefreshQueued) continue;
        _updateScreenState(() {
          _closedOrders = closed;
          _closedOrdersErrorMessage = null;
          _reconnectingOrderReads.remove(_OrdersReadSection.closed);
        });
      } catch (error) {
        if (!mounted) return;
        if (_closedOrdersRefreshQueued) continue;
        _updateScreenState(() {
          _markOrdersReadConnectionError(_OrdersReadSection.closed, error);
          _closedOrdersErrorMessage =
              error is MobileApiException && error.message.trim().isNotEmpty
                  ? error.message
                  : 'Yopilgan orderlar yuklanmadi';
        });
      }
      if (!_closedOrdersRefreshQueued) return;
    }
  }

  Future<void> _refreshCompletionRequests() async {
    if (widget.workerMode) {
      return;
    }
    final generation = ++_completionRequestsGeneration;
    try {
      final loader = widget.completionRequestsLoader ??
          MobileApi.instance.adminProductionMapCompletionRequests;
      final requests = await loader();
      if (!mounted || generation != _completionRequestsGeneration) {
        return;
      }
      _updateScreenState(() {
        _completionRequests = requests;
        _completionRequestsErrorMessage = null;
        _reconnectingOrderReads.remove(_OrdersReadSection.completionRequests);
      });
    } catch (error) {
      if (!mounted || generation != _completionRequestsGeneration) {
        return;
      }
      _updateScreenState(() {
        _markOrdersReadConnectionError(_OrdersReadSection.completionRequests, error);
        _completionRequestsErrorMessage =
            error is MobileApiException && error.message.trim().isNotEmpty
                ? error.message
                : 'Tugatish so‘rovlari yuklanmadi';
      });
    }
  }

  Future<void> _refreshWorkflowAudit({bool force = false}) async {
    if (_adminPaging) return _loadAdminWindow(_adminWindow('audit'), force: force);
    if (_workflowAuditLoading ||
        (!force && _workflowAudit != null && _workflowAuditError == null)) {
      return;
    }
    _workflowAuditLoading = true;
    if (mounted) {
      _updateScreenState(() {
        _workflowAuditError = null;
      });
    }
    try {
      final report = await MobileApi.instance.adminProductionMapAudit();
      if (!mounted) {
        return;
      }
      _updateScreenState(() {
        _workflowAudit = report;
        _workflowAuditError = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _updateScreenState(() {
        _workflowAuditError = error is MobileApiException
            ? error.message
            : 'Ish jarayoni tekshiruvi yuklanmadi';
      });
    } finally {
      _workflowAuditLoading = false;
      if (mounted) {
        _updateScreenState(() {});
      }
    }
  }

  Future<void> _refreshMapsAndApparatus({bool initial = false}) async {
    if (_adminPaging) {
      await _refreshAdminPagedView();
      return;
    }
    // Legacy path kept for compatibility. Initial loads must use
    // [_refreshCanonicalInitial] (parallel snapshot + apparatus, single
    // atomic apply) to avoid title/subtitle flicker.
    if (initial) {
      await _refreshCanonicalInitial();
      return;
    }
    if (_mapsRefreshInFlight) {
      return;
    }
    _mapsRefreshInFlight = true;
    final readScope = currentSessionReadScope();
    try {
      final loaded = await loadProductionOrdersAndApparatus();
      if (!mounted || readScope != currentSessionReadScope()) {
        return;
      }
      final orders = loaded.orders;
      final apparatus = loaded.apparatus;
      if ((!widget.workerMode || _apparatusReadScope == readScope) &&
          !ordersOrApparatusChanged(
            currentOrders: _orders,
            nextOrders: orders,
            currentApparatus: _apparatus,
            nextApparatus: apparatus,
          )) {
        return;
      }
      if (widget.workerMode &&
          _workerTabCountFor(apparatus) !=
              _tabController.length) {
        _recreateWorkerTabController(apparatus);
      }
      _applyLoadedProductionMapOrdersAndApparatus(
        orders: orders,
        apparatus: apparatus,
        readScope: readScope,
        initial: false,
      );
      if (!widget.supplyViewerMode) {
        unawaited(_refreshOrderBaseMetraj(orders));
      }
    } catch (_) {
      // Background refreshes keep the last good state on screen.
    } finally {
      _mapsRefreshInFlight = false;
    }
  }

  /// Canonical cold-load: parallel snapshot + apparatus, one atomic apply.
  ///
  /// First non-loading frame already carries the final title/subtitle.
  /// Legacy backends without `maps` fall back to a single
  /// `adminProductionMaps()` fetch, still applied in one transaction.
  Future<void> _refreshCanonicalInitial() {
    if (_adminPaging) return _refreshAdminPagedView();
    return _initialRefresh ??= _refreshCanonicalInitialOnce().whenComplete(() {
      _initialRefresh = null;
    });
  }

  Future<void> _refreshCanonicalInitialOnce() async {
    final windowGeneration = _workerQueueWindowGeneration;
    final readScope = currentSessionReadScope();
    try {
      final pending = Future.wait<Object>([
        // Join existing scoped reads rather than bypassing the warm request.
        _readOrdersSnapshot(),
        _readOrdersApparatus(),
      ], eagerError: true);
      // Keep the API's existing download budget on weak factory networks.
      // Eager errors still recover immediately instead of waiting for siblings.
      final results = await (widget.workerMode
          ? pending.timeout(const Duration(seconds: 10)) : pending);
      if (!mounted || readScope != currentSessionReadScope() ||
          windowGeneration != _workerQueueWindowGeneration) {
        return;
      }
      final queueSnapshot = results[0] as AdminApparatusQueueSnapshot;
      final apparatus = results[1] as List<AdminApparatus>;
      List<ProductionMapSaved> orders;
      if (queueSnapshot.maps.isNotEmpty || queueSnapshot.epoch.isNotEmpty) {
        orders = _ordersInQueueSnapshot(queueSnapshot);
      } else {
        final legacyMaps = await MobileApi.instance.adminProductionMaps();
        if (!mounted || readScope != currentSessionReadScope()) return;
        orders = productionOrdersFromMaps(legacyMaps);
      }
      if (!mounted || readScope != currentSessionReadScope() ||
          windowGeneration != _workerQueueWindowGeneration) {
        return;
      }
      // If a live snapshot already applied a newer revision, do not let an
      // older REST response overwrite it.
      final decision = canonicalSnapshotDecision(
        incomingRevision: queueSnapshot.revision,
        lastAppliedRevision: _lastAppliedSnapshotRevision,
        incomingEpoch: queueSnapshot.epoch,
        lastAppliedEpoch: _lastAppliedSnapshotEpoch,
        retiredEpochs: _retiredSnapshotEpochs,
      );
      if (decision == CanonicalSnapshotDecision.ignoreStale ||
          _snapshotBehindSequenceMoves(queueSnapshot)) {
        _scheduleWorkerRecovery();
        return;
      }
      _canonicalCacheAwaitingValidation = false;
      _canonicalCacheHasLiveExtras = queueSnapshot is AdminProductionMapLiveSnapshot;
      if (decision == CanonicalSnapshotDecision.ignoreDuplicate &&
          !_queueSnapshotNeedsReconcile) {
        // A same-revision reply still proves recovery. Do not leave a resume
        // error covering valid rows, including a genuinely empty queue.
        if (widget.workerMode &&
            _workerTabCountFor(apparatus) !=
                _tabController.length) {
          _recreateWorkerTabController(apparatus);
        }
        _updateScreenState(() {
          _setApparatusCatalog(apparatus, readScope);
          _workerCatalogReady = true;
          _clearOrdersLoadError();
        });
        return;
      }
      if (queueSnapshot.revision != null) {
        _rememberSnapshotVersion(queueSnapshot);
      }
      _liveReconnectAttempt = 0;
      if (widget.workerMode &&
          _workerTabCountFor(apparatus) !=
              _tabController.length) {
        _recreateWorkerTabController(apparatus);
      }
      _updateScreenState(() {
        _workerCatalogReady = true;
        _queueSnapshotNeedsReconcile = false;
        _loadError = null;
        _orders = orders;
        _setApparatusCatalog(apparatus, readScope);
        _replaceQueueSnapshotMaps(queueSnapshot);
        if (queueSnapshot is AdminProductionMapLiveSnapshot) {
          _replaceLiveSnapshotExtras(queueSnapshot);
        }
        if (!widget.workerMode) {
          _syncSelectedSequenceApparatus(apparatus);
          _syncMoveApparatusDefaults(apparatus);
        }
        _clearOrdersLoadError();
      });
      if (queueSnapshot is AdminProductionMapLiveSnapshot) {
        _showNewRejectedCompletionDecisionNotices(queueSnapshot.completionRequestDecisions);
      }
      if (!widget.supplyViewerMode) {
        unawaited(_refreshOrderBaseMetraj(orders));
      }
    } catch (error) {
      if (mounted) {
        if (windowGeneration == _workerQueueWindowGeneration) {
          _discardCanonicalCacheOnError(error);
          _applyInitialProductionMapLoadError(error);
        }
      }
    }
  }

  /// Background apparatus refresh without touching `_orders`.
  /// Orders arrive only via the revisioned queue/live snapshot authority.
  Future<void> _refreshApparatusCatalog() async {
    final readScope = currentSessionReadScope();
    final sessionRevision = AppSession.instance.revision.value;
    final cacheGeneration = ProductionSnapshotStore.instance.generation;
    bool isCurrent() =>
        mounted &&
        readScope == currentSessionReadScope() &&
        sessionRevision == AppSession.instance.revision.value &&
        cacheGeneration == ProductionSnapshotStore.instance.generation;
    try {
      final apparatus = await _readOrdersApparatus();
      if (!isCurrent()) return;
      if (_workerCatalogReady &&
          (!widget.workerMode || _apparatusReadScope == readScope) &&
          sameApparatusRevisions(_apparatus, apparatus)) {
        return;
      }
      if (widget.workerMode &&
          _workerTabCountFor(apparatus) !=
              _tabController.length) {
        _recreateWorkerTabController(apparatus);
      }
      _updateScreenState(() {
        _setApparatusCatalog(apparatus, readScope);
        _workerCatalogReady = true;
        if (_canonicalQueueSnapshot != null && !_queueSnapshotNeedsReconcile) {
          _clearOrdersLoadError();
        }
        if (!widget.workerMode) {
          _syncSelectedSequenceApparatus(apparatus);
          _syncMoveApparatusDefaults(apparatus);
        }
      });
    } catch (error) {
      if (isCurrent() && !_workerCatalogReady && _workerLiveHealthy &&
          _canRetryWorkerRead(error)) {
        _scheduleWorkerRecovery();
      }
    }
  }

  void _applyLoadedProductionMapOrdersAndApparatus({
    required List<ProductionMapSaved> orders,
    required List<AdminApparatus> apparatus,
    required String readScope,
    required bool initial,
  }) {
    _updateScreenState(() {
      _loadError = null;
      _orders = orders;
      _setApparatusCatalog(apparatus, readScope);
      if (!widget.workerMode) {
        _syncSelectedSequenceApparatus(apparatus);
        _syncMoveApparatusDefaults(apparatus);
      }
      if (initial) {
        _loading = false;
      }
    });
  }

  Future<void> _restoreSavedSequenceApparatusPreference() async {
    await SequenceApparatusStore.instance.loadSavedApparatusId();
    if (!mounted || widget.workerMode || _userChangedSequenceApparatus) {
      return;
    }
    if (_apparatus.isNotEmpty) {
      _updateScreenState(() {
        _syncSelectedSequenceApparatus(_apparatus, forceRemembered: true);
      });
    }
  }

  void _syncSelectedSequenceApparatus(
    List<AdminApparatus> apparatus, {
    bool forceRemembered = false,
  }) {
    if (apparatus.isEmpty) {
      _selectedApparatus = null;
      return;
    }

    final current = _selectedApparatus;
    final currentInList = current == null
        ? null
        : SequenceApparatusStore.instance.resolveApparatus(
            apparatus,
            id: current.id,
            name: current.name,
          );

    final remembered = SequenceApparatusStore.instance.resolveApparatus(
      apparatus,
    );

    if (_userChangedSequenceApparatus && currentInList != null) {
      _selectedApparatus = currentInList;
      return;
    }

    if (forceRemembered && remembered != null) {
      _selectedApparatus = remembered;
      return;
    }

    if (currentInList != null) {
      _selectedApparatus = currentInList;
    } else if (remembered != null) {
      _selectedApparatus = remembered;
    } else {
      _selectedApparatus = apparatus.first;
    }
  }

  void _applyInitialProductionMapLoadError(Object error) {
    final retryable = _canRetryWorkerRead(error);
    if (widget.workerMode) _workerRetryAllowed = retryable;
    if (_workerCatalogReady && (widget.workerMode || retryable)) {
      _invalidateQueueSnapshotContract(_workerReadErrorText(error),
        reconnecting: retryable);
      return;
    }
    _updateScreenState(() {
      _loading = false;
      if (retryable) {
        _reconnectingOrderReads.add(_OrdersReadSection.initial);
      } else {
        _reconnectingOrderReads.remove(_OrdersReadSection.initial);
      }
      _loadError = widget.workerMode
          ? _workerReadErrorText(error)
          : error is MobileApiException && !retryable
              ? error.message
              : 'Reja menu yuklanmadi';
    });
    _scheduleWorkerRecovery();
  }

  Future<void> _refreshOrderBaseMetraj(List<ProductionMapSaved> orders) async {
    if (widget.workerMode && _canonicalQueueSnapshot?.isWorkerList == true) {
      return;
    }
    try {
      await CalculateOrderTemplateStore.instance.load(force: true);
    } catch (_) {
      return;
    }
    if (!mounted) {
      return;
    }
    final templates = CalculateOrderTemplateStore.instance.templates;
    final metrics = await loadProductionOrderMetrics(orders, templates);
    if (!mounted) {
      return;
    }
    // Canonical customer authority is snapshot.orderCustomers with
    // map.customerName fallback. Template-derived customers must never
    // rewrite the card subtitle (would cause a delayed label flicker), so
    // only metraj/kg are applied here.
    _updateScreenState(() {
      _baseMetrajByMapId = metrics.baseMetrajByMapId;
      _orderKgByMapId = metrics.orderKgByMapId;
    });
  }

  Future<void> _load() {
    _workerRetryAllowed = true;
    return _refreshLive(initial: true);
  }
}
