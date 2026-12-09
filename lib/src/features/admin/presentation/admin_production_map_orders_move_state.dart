part of 'admin_production_map_orders_screen.dart';

class _PendingSequenceMove {
  _PendingSequenceMove({
    required this.orderId,
    required this.beforeId,
    required this.afterId,
    required this.scope,
    required this.visibleOrderIds,
  });

  final String orderId;
  final String? beforeId;
  final String? afterId;
  final String scope;
  final Set<String> visibleOrderIds;
  String? expectedVersion;
  String? idempotencyKey;
  List<String>? canonicalOrderIds;
  int conflicts = 0;
  int connectionFailures = 0;
  bool requestedVersion = false;
}

class _ApparatusTransferReasonDialog extends StatefulWidget {
  const _ApparatusTransferReasonDialog({
    required this.orderCount,
    required this.from,
    required this.to,
  });
  final int orderCount;
  final AdminApparatus from;
  final AdminApparatus to;

  @override
  State<_ApparatusTransferReasonDialog> createState() =>
      _ApparatusTransferReasonDialogState();
}

class _ApparatusTransferReasonDialogState
    extends State<_ApparatusTransferReasonDialog> {
  late final TextEditingController _controller;
  String _validationMessage = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(context.l10n.adminText('production.transfer.title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.adminText(
                'production.transfer.message',
                values: {
                  'count': widget.orderCount,
                  'from': widget.from.name,
                  'to': widget.to.name,
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('apparatus-transfer-reason'),
              controller: _controller,
              autofocus: true,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: context.l10n.adminText(
                  'production.transfer.reason',
                ),
                hintText: context.l10n.adminText(
                  'production.transfer.hint',
                ),
                errorText:
                    _validationMessage.isEmpty ? null : _validationMessage,
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: () {
                  final reason = _controller.text.trim();
                  if (reason.isEmpty) {
                    setState(() {
                      _validationMessage = context.l10n.adminText(
                        'production.transfer.required',
                      );
                    });
                    return;
                  }
                  Navigator.of(context).pop(reason);
                },
                child: Text(
                  context.l10n.adminText('production.transfer.move'),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.l10n.adminText('action.cancel')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension _AdminProductionMapOrdersMoveState
    on _AdminProductionMapOrdersScreenState {
  void _syncMoveApparatusDefaults(List<AdminApparatus> source) {
    final defaults = _moveApparatusDefaults(
      source: source,
      currentTop: _moveTopApparatus,
      currentBottom: _moveBottomApparatus,
    );
    _moveTopApparatus = defaults.top;
    _moveBottomApparatus = defaults.bottom;
    if (_adminPaging) _configureAdminWarmMovePages();
  }

  List<ProductionMapSaved> _moveOrdersForApparatus({
    required AdminApparatus source,
    required AdminApparatus target,
  }) {
    if (_adminPaging) {
      return _adminWindow('move', apparatus: _pageApparatus(source),
          target: _pageApparatus(target)).orders;
    }
    if (_isMoveUnassignedApparatus(source)) {
      if (_isMoveUnassignedApparatus(target)) {
        return const [];
      }
      return _alternativeOrdersForApparatus(target);
    }
    if (_isMoveUnassignedApparatus(target)) {
      return _ordersForApparatus(source)
          .where(
            (order) =>
                _canMoveOrderToApparatus(order, target, source: source) ||
                _isUnassignedAlternativeCandidateForApparatus(
                  order: order,
                  apparatus: source,
                ),
          )
          .toList(growable: false);
    }
    return _ordersForApparatus(source)
        .where(
          (order) => _canMoveOrderToApparatus(order, target, source: source),
        )
        .toList(growable: false);
  }

  Future<void> _reorderSelectedApparatusOrders(
    int oldIndex,
    int newIndex,
  ) async {
    if (widget.readOnly || _salesManager || _searchQuery.trim().isNotEmpty ||
        (_adminPaging && _queueSnapshotContractError)) {
      return;
    }
    final apparatus = _selectedApparatus;
    if (apparatus == null) {
      return;
    }
    // Admin reorder uses the cached sequence version immediately. The server
    // atomically rejects stale versions; live validation continues separately.
    if (_queuePolicyForApparatus(
          apparatus,
          queuePoliciesByApparatus: _queuePoliciesByApparatus,
        ) == ApparatusQueuePolicy.freePick) {
      return;
    }
    final orders = List<ProductionMapSaved>.from(
      _ordersForApparatus(apparatus),
    );
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= orders.length ||
        newIndex < 0 ||
        newIndex >= orders.length) {
      return;
    }
    final moved = orders[oldIndex];
    final summary = _adminPaging ? _adminSequenceRows[moved.map.id] : null;
    if (summary != null && !summary.canReorder) return;
    final movedState = _moveOrderQueueState(moved, apparatus);
    final isMovedFrozen = summary?.frozen ?? adminProductionMapOrderControlFor(
      _orderControlsByOrderId,
      moved.map.id.trim(),
    ).isFrozen;
    if (movedState.blocksSequenceReorder || isMovedFrozen ||
        movedState == ApparatusQueueOrderState.frozen) {
      return;
    }

    var lastActiveIndex = -1;
    for (var i = 0; i < orders.length; i++) {
      if (i == oldIndex) continue;
      if (_moveOrderQueueState(orders[i], apparatus).blocksSequenceReorder) {
        // onReorderItem's target is the final index after removing the row.
        lastActiveIndex = i > oldIndex ? i - 1 : i;
      }
    }
    var targetIndex = newIndex;
    if (lastActiveIndex != -1 && targetIndex <= lastActiveIndex) {
      targetIndex = lastActiveIndex + 1;
    }
    if (targetIndex >= orders.length) {
      targetIndex = orders.length - 1;
    }
    if (oldIndex == targetIndex) {
      return;
    }

    // Frozen rows remain visible with their status color, but the server's
    // editable queue excludes them. Never use one as a before/after anchor.
    bool isSequenceMember(ProductionMapSaved order) {
      final row = _adminPaging ? _adminSequenceRows[order.map.id] : null;
      return !(row?.frozen ?? adminProductionMapOrderControlFor(
          _orderControlsByOrderId, order.map.id.trim()).isFrozen) &&
          _moveOrderQueueState(order, apparatus) != ApparatusQueueOrderState.frozen;
    }
    final previousIds = orders.where(isSequenceMember)
        .map((order) => order.map.id).toList();
    orders.removeAt(oldIndex);
    orders.insert(targetIndex, moved);
    final apparatusKey = apparatus.id.trim();
    final orderIds = orders.where(isSequenceMember)
        .map((order) => order.map.id).toList();
    if (listEquals(previousIds, orderIds)) return;
    final movedIndex = orderIds.indexOf(moved.map.id);
    final before = movedIndex + 1 < orderIds.length
        ? orderIds[movedIndex + 1] : null;
    final after = before == null && movedIndex > 0
        ? orderIds[movedIndex - 1] : null;
    _updateScreenState(() {
      _pendingSequenceMoves.putIfAbsent(apparatusKey, () => []).add(
        _PendingSequenceMove(
          orderId: moved.map.id, beforeId: before, afterId: after,
          scope: _sequenceWriteScope,
          visibleOrderIds: orderIds.toSet(),
        ),
      );
    });
    await _drainSequenceMoves(apparatusKey);
  }

  String get _sequenceWriteScope =>
      '${MobileApi.baseUrl}|${AppSession.instance.profile?.role}|${AppSession.instance.profile?.ref}';

  // Keep server state separate from local drag intentions. A live snapshot or
  // an acknowledgement must never erase a drag that is still waiting to send.
  Map<String, List<String>> get _displaySequenceByApparatus => {
    for (final entry in _sequenceByApparatus.entries)
      entry.key: _projectSequenceMoves(entry.key, entry.value),
  };

  List<String> _projectSequenceMoves(String apparatus, List<String> canonical) {
    final ids = List<String>.from(canonical);
    for (final move in _pendingSequenceMoves[apparatus] ?? <_PendingSequenceMove>[]) {
      if (move.scope != _sequenceWriteScope || !ids.contains(move.orderId)) continue;
      if (move.beforeId != null && !ids.contains(move.beforeId)) continue;
      if (move.afterId != null && !ids.contains(move.afterId)) continue;
      ids.remove(move.orderId);
      final index = move.beforeId != null ? ids.indexOf(move.beforeId!)
          : move.afterId != null ? ids.indexOf(move.afterId!) + 1 : ids.length;
      ids.insert(index, move.orderId);
    }
    return ids;
  }

  void _requestSequenceReconcile(String apparatus) {
    _sequenceNeedsSnapshot.add(apparatus);
    _queueSnapshotGeneration++;
    _queueSnapshotNeedsReconcile = true;
    unawaited(_refreshQueueSnapshot());
  }

  void _resumeSequenceMoves() {
    // Snapshot application runs inside setState. Start writes after that
    // atomic state update, and retain transport backoff across polling reads.
    scheduleMicrotask(() {
      if (!mounted) return;
      for (final apparatus in _pendingSequenceMoves.keys.toList()) {
        if (!_sequenceRetryTimers.containsKey(apparatus)) {
          unawaited(_drainSequenceMoves(apparatus));
        }
      }
    });
  }

  void _cancelSequenceMoves(String apparatus, String message) {
    _sequenceRetryTimers.remove(apparatus)?.cancel();
    _updateScreenState(() => _pendingSequenceMoves.remove(apparatus));
    showAdminTopNotice(context, message, icon: Icons.warning_amber_rounded, tone: AdminTopNoticeTone.error);
    _requestSequenceReconcile(apparatus);
  }

  Future<void> _drainSequenceMoves(String apparatus) async {
    if (!mounted || _sequenceRetryTimers.containsKey(apparatus) ||
        !_sequenceWritesInFlight.add(apparatus)) {
      return;
    }
    try {
      while (mounted) {
        final pending = _pendingSequenceMoves[apparatus];
        if (pending == null || pending.isEmpty) break;
        if (_queuePoliciesByApparatus[apparatus]?.policy ==
            ApparatusQueuePolicy.freePick) {
          _updateScreenState(() => _pendingSequenceMoves.remove(apparatus));
          break;
        }
        final move = pending.first;
        if (move.scope != _sequenceWriteScope) {
          _updateScreenState(() => _pendingSequenceMoves.remove(apparatus));
          break;
        }
        if (_sequenceNeedsSnapshot.contains(apparatus)) break;
        if (move.expectedVersion == null) {
          final version = _sequenceVersions[apparatus] ?? '';
          if (version.isEmpty) {
            if (move.requestedVersion) {
              _cancelSequenceMoves(apparatus,
                  'Server navbat versiyasini bermadi. Sahifani yangilang.');
            } else {
              move.requestedVersion = true;
              _requestSequenceReconcile(apparatus);
            }
            break;
          }
          final ids = _sequenceByApparatus[apparatus] ?? const <String>[];
          if (!ids.contains(move.orderId) ||
              (move.beforeId != null && !ids.contains(move.beforeId)) ||
              (move.afterId != null && !ids.contains(move.afterId))) {
            _cancelSequenceMoves(apparatus,
                'Buyurtmalar tarkibi o‘zgardi. Yangilangan navbatda qayta suring.');
            break;
          }
          move.expectedVersion = version;
          final canonical = _canonicalQueueSnapshot;
          if (!_adminPaging && !widget.workerMode && canonical != null &&
              canonical.scope.isEmpty && canonical.epoch == _lastAppliedSnapshotEpoch &&
              canonical.sequenceVersions[apparatus] == version &&
              listEquals(canonical.sequences[apparatus], ids)) {
            // Persist this exact complete baseline across timeout retries,
            // alongside the immutable command version and idempotency key.
            move.canonicalOrderIds = List<String>.unmodifiable(ids);
          }
          final random = Random.secure();
          move.idempotencyKey = List.generate(16,
              (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        }
        final epoch = _lastAppliedSnapshotEpoch;
        final adminAccount = _adminPaging ? _adminPageAccount : null;
        final adminWindow = _adminPaging
            ? _adminWindow('sequence', apparatus: apparatus) : null;
        try {
          final result = await MobileApi.instance.adminMoveProductionMapSequence(
            apparatus: apparatus, orderId: move.orderId,
            beforeOrderId: move.beforeId, afterOrderId: move.afterId,
            expectedVersion: move.expectedVersion!,
            idempotencyKey: move.idempotencyKey!,
            canonicalOrderIds: move.canonicalOrderIds,
          );
          if (!mounted) return;
          if (move.scope != _sequenceWriteScope ||
              (adminAccount != null && adminAccount != _adminPageAccount)) {
            _updateScreenState(() => _pendingSequenceMoves.remove(apparatus));
            return;
          }
          final responseEpoch = result.epoch.isEmpty ? epoch : result.epoch;
          final coveredByPage = adminWindow != null &&
              _adminWindowCoversSequenceAck(adminWindow, AdminSequenceMoveResult(
                result.orderIds, result.version, result.adjusted,
                revision: result.revision, epoch: responseEpoch,
              ));
          final currentVersion = _sequenceVersions[apparatus];
          final currentRevision = _sequenceRevisions[apparatus];
          final stillCurrent = responseEpoch == _lastAppliedSnapshotEpoch &&
              (currentRevision == null || result.revision == null ||
                  result.revision! >= currentRevision) &&
              (currentVersion == move.expectedVersion || currentVersion == result.version);
          _queueSnapshotGeneration++;
          _queueSnapshotNeedsReconcile = true;
          _updateScreenState(() {
            if (stillCurrent && !coveredByPage) {
              if (_adminPaging) {
                _rememberAdminSequenceAck(apparatus, result, window: adminWindow);
              }
              _sequenceByApparatus[apparatus] = result.orderIds;
              _sequenceVersions[apparatus] = result.version;
              if (result.revision != null) {
                _sequenceRevisions[apparatus] = result.revision!;
              }
            }
            pending.removeAt(0);
            if (pending.isEmpty) _pendingSequenceMoves.remove(apparatus);
            if (_adminPaging) _rebuildAdminPageState();
          });
          if (result.adjusted && stillCurrent) {
            final position = result.orderIds.where(move.visibleOrderIds.contains)
                .toList().indexOf(move.orderId) + 1;
            showAdminTopNotice(context,
                context.l10n.adminText('sequence.nearest_position',
                    values: {'position': position}),
                icon: Icons.info_outline, tone: AdminTopNoticeTone.success);
          }
          if (!stillCurrent && !coveredByPage) {
            _requestSequenceReconcile(apparatus);
            break;
          }
        } catch (error) {
          if (!mounted) return;
          if (move.scope != _sequenceWriteScope ||
              (adminAccount != null && adminAccount != _adminPageAccount)) {
            _updateScreenState(() => _pendingSequenceMoves.remove(apparatus));
            break;
          }
          if (error is MobileApiException && error.code == 'queue_reorder_conflict' &&
              move.conflicts++ < 3) {
            // A 409 definitively did not commit this attempt. Rebase this
            // intention only after a fresh snapshot, with a NEW command key.
            move.expectedVersion = null;
            move.idempotencyKey = null;
            move.canonicalOrderIds = null;
            _requestSequenceReconcile(apparatus);
            break;
          }
          final transient = error is TimeoutException || error is http.ClientException ||
              (error is MobileApiException &&
                  (error.statusCode == 408 || error.statusCode == 429 ||
                   (error.statusCode ?? 0) >= 500));
          if (transient) {
            // The write may already have committed. Keep the exact body/key;
            // retry receipts in PostgreSQL survive backend restarts.
            move.connectionFailures++;
            if (move.connectionFailures == 1) {
              showAdminTopNotice(context,
                  'Aloqa tiklangach, navbatdagi o‘zgarishlar saqlanadi.',
                  icon: Icons.info_outline, tone: AdminTopNoticeTone.error);
            }
            final delay = 1 << min(move.connectionFailures - 1, 3);
            _sequenceRetryTimers.remove(apparatus)?.cancel();
            _sequenceRetryTimers[apparatus] = Timer(Duration(seconds: delay), () {
              _sequenceRetryTimers.remove(apparatus);
              if (mounted) unawaited(_drainSequenceMoves(apparatus));
            });
          } else {
            _cancelSequenceMoves(apparatus, _adminActionErrorText(error,
                'Ketma-ketlik saqlanmadi. Navbat qayta yuklanmoqda.'));
          }
          break;
        }
      }
    } finally {
      _sequenceWritesInFlight.remove(apparatus);
      if (mounted && !_sequenceNeedsSnapshot.contains(apparatus)) {
        // Reconcile action controls as well as ordering. Never clear a valid
        // fingerprint while this read is pending or if the network is down.
        if (_adminPaging) {
          _settleAdminSequenceWrite(apparatus);
        } else {
          unawaited(_refreshQueueSnapshot());
        }
      }
    }
  }

  void _toggleMoveOrderSelection(String orderId) {
    if (widget.readOnly || _salesManager) {
      return;
    }
    final normalized = orderId.trim();
    _updateScreenState(() {
      if (_selectedMoveOrderIds.contains(normalized)) {
        _selectedMoveOrderIds.remove(normalized);
      } else {
        _selectedMoveOrderIds.add(normalized);
      }
    });
  }

  _MoveDragPayload _buildMoveDragPayload({
    required ProductionMapSaved order,
    required AdminApparatus source,
    required List<ProductionMapSaved> zoneOrders,
  }) {
    return _moveDragPayload(
      order: order,
      source: source,
      zoneOrders: zoneOrders,
      selectedOrderIds: _selectedMoveOrderIds,
    );
  }

  void _clearMoveDragState() {
    _updateScreenState(() {
      _draggingMoveOrders = const [];
      _draggingMoveSource = null;
    });
  }

  void _applySavedMoveOrders({
    required Set<String> orderIds,
    required Map<String, ProductionMapSaved> savedById,
  }) {
    _updateScreenState(() {
      _selectedMoveOrderIds.removeAll(orderIds);
      _orders = _mergeSavedProductionMapOrders(_orders, savedById);
    });
    // Dispatch changes backend-owned visibility as well as map metadata.
    // Discard pre-save reads and reconcile without waiting for the next poll.
    _queueSnapshotGeneration++;
    _queueSnapshotNeedsReconcile = true;
    unawaited(_refreshQueueSnapshot());
  }

  Future<void> _resyncAfterMoveActionError(
    Object error,
    String fallbackMessage,
  ) async {
    if (!mounted) {
      return;
    }
    showAdminTopNotice(
      context,
      _adminActionErrorText(error, fallbackMessage),
      icon: Icons.warning_amber_rounded,
      tone: AdminTopNoticeTone.error,
    );
    await _load();
  }

  ApparatusQueueOrderState _moveOrderQueueState(
    ProductionMapSaved order,
    AdminApparatus apparatus,
  ) {
    final states = _queueStatesForApparatus(
      apparatus,
      queueStatesByApparatus: _queueStatesByApparatus,
    );
    return apparatusQueueOrderStateFromRaw(states[order.map.id.trim()]);
  }

  bool _moveOrderRequiresSessionTransfer(
    ProductionMapSaved order,
    AdminApparatus apparatus,
  ) {
    final state = _moveOrderQueueState(order, apparatus);
    if (state == ApparatusQueueOrderState.paused) return true;
    if (state != ApparatusQueueOrderState.pending) return false;
    final mode = _queueActionControlsByApparatus[apparatus.id.trim()]
        ?[order.map.id.trim()]?.interaction?.mode;
    return mode == AdminQueueInteractionMode.requeuedWaiting ||
        mode == AdminQueueInteractionMode.requeuedReady;
  }

  Future<String?> _askApparatusTransferReason({
    required int orderCount,
    required AdminApparatus from,
    required AdminApparatus to,
  }) async {
    return showDialog<String>(
      context: context,
      builder: (context) => _ApparatusTransferReasonDialog(
        orderCount: orderCount,
        from: from,
        to: to,
      ),
    );
  }

  Future<void> _moveOrdersBetweenApparatus({
    required List<ProductionMapSaved> orders,
    required AdminApparatus from,
    required AdminApparatus to,
  }) async {
    if (_apparatusMoveInFlight) return;
    _apparatusMoveInFlight = true;
    try {
      await _performOrdersBetweenApparatusMove(orders: orders, from: from, to: to);
    } finally {
      _apparatusMoveInFlight = false;
    }
  }

  Future<void> _performOrdersBetweenApparatusMove({
    required List<ProductionMapSaved> orders,
    required AdminApparatus from,
    required AdminApparatus to,
  }) async {
    if (_adminPaging &&
        (_queueSnapshotNeedsReconcile || _queueSnapshotContractError)) {
      return;
    }
    if (_isMoveUnassignedApparatus(from) && !_isMoveUnassignedApparatus(to)) {
      await _assignAlternativeOrdersToApparatus(orders: orders, apparatus: to);
      return;
    }
    if (!_isMoveUnassignedApparatus(from) && _isMoveUnassignedApparatus(to)) {
      await _returnOrdersToUnassigned(orders: orders, source: from);
      return;
    }
    if (widget.readOnly || _salesManager ||
        from.id.trim() == to.id.trim() ||
        _isMoveUnassignedApparatus(from) ||
        _isMoveUnassignedApparatus(to) ||
        orders.isEmpty) {
      return;
    }
    final blocked = orders.any(
      (order) => !_canMoveOrderToApparatus(order, to, source: from),
    );
    if (blocked) {
      showAdminTopNotice(
        context,
        context.l10n.adminText('production.move.invalid_target'),
        icon: Icons.warning_amber_rounded,
        tone: AdminTopNoticeTone.error,
      );
      return;
    }
    final orderIds = _productionMapOrderIdSet(orders);
    final inProgressOrders = orders
        .where(
          (order) =>
              _moveOrderQueueState(order, from) ==
              ApparatusQueueOrderState.inProgress,
        )
        .toList(growable: false);
    if (inProgressOrders.isNotEmpty) {
      _clearMoveDragState();
      showAdminTopNotice(
        context,
        context.l10n.adminText('production.move.in_progress'),
        icon: Icons.warning_amber_rounded,
        tone: AdminTopNoticeTone.error,
      );
      return;
    }
    final transferOrders = orders
        .where(
          (order) => _moveOrderRequiresSessionTransfer(order, from),
        )
        .toList(growable: false);
    final pendingOrders = orders
        .where(
          (order) =>
              _moveOrderQueueState(order, from) ==
              ApparatusQueueOrderState.pending &&
              !_moveOrderRequiresSessionTransfer(order, from),
        )
        .toList(growable: false);
    _clearMoveDragState();
    final scope = currentSessionReadScope();
    String? transferReason;
    if (transferOrders.isNotEmpty) {
      transferReason = await _askApparatusTransferReason(
        orderCount: transferOrders.length,
        from: from,
        to: to,
      );
      if (transferReason == null || !mounted || currentSessionReadScope() != scope) {
        return;
      }
    }
    final savedById = <String, ProductionMapSaved>{};
    try {
      final transferTimestamp = DateTime.now().microsecondsSinceEpoch;
      for (var index = 0; index < transferOrders.length; index++) {
        final order = transferOrders[index];
        final saved = await MobileApi.instance.adminTransferProductionMapOrder(
          orderId: order.map.id,
          fromApparatus: from.id,
          toApparatus: to.id,
          reason: transferReason!,
          idempotencyKey:
              'app-transfer-${order.map.id.trim()}-$transferTimestamp-$index',
        );
        if (!mounted || currentSessionReadScope() != scope) return;
        savedById[order.map.id.trim()] = saved;
      }
      if (pendingOrders.isNotEmpty) {
        final saved =
            await MobileApi.instance.adminMoveProductionMapOrdersBatch(
          mapIds: pendingOrders
              .map((order) => order.map.id)
              .toList(growable: false),
          fromApparatus: from.id,
          toApparatus: to.id,
        );
        if (!mounted || currentSessionReadScope() != scope) return;
        savedById.addAll(
          _savedProductionMapOrdersByIdOrThrow(
            saved: saved,
            expectedOrderIds: _productionMapOrderIdSet(pendingOrders),
            incompleteMessage: context.l10n.adminText(
              'production.move.incomplete',
            ),
          ),
        );
      }
      if (!mounted) {
        return;
      }
      final completeSavedById = _savedProductionMapOrdersByIdOrThrow(
        saved: savedById.values.toList(growable: false),
        expectedOrderIds: orderIds,
        incompleteMessage: context.l10n.adminText(
          'production.move.incomplete',
        ),
      );
      _applySavedMoveOrders(
        orderIds: orderIds,
        savedById: completeSavedById,
      );
      await _refreshLive();
      if (!mounted) {
        return;
      }
      showAdminTopNotice(
        context,
        _moveOrdersSuccessText(context.l10n, orders.length),
        tone: AdminTopNoticeTone.success,
      );
    } catch (error) {
      if (!mounted || currentSessionReadScope() != scope) return;
      if (savedById.isNotEmpty) {
        _applySavedMoveOrders(orderIds: savedById.keys.toSet(), savedById: savedById);
        showAdminTopNotice(context, context.l10n.adminText('production.move.partial',
            values: {'moved': savedById.length, 'total': orders.length}),
            icon: Icons.warning_amber_rounded, tone: AdminTopNoticeTone.error);
        await _load();
        return;
      }
      await _resyncAfterMoveActionError(
        error,
        context.l10n.adminText('production.move.failed'),
      );
    }
  }

  Future<void> _returnOrdersToUnassigned({
    required List<ProductionMapSaved> orders,
    required AdminApparatus source,
  }) async {
    if (widget.readOnly || _salesManager || orders.isEmpty) {
      return;
    }
    final convertedMaps = _returnAssignedMapsToAlternatives(
      orders: orders,
      source: source,
    );
    if (convertedMaps == null) {
      showAdminTopNotice(
        context,
        context.l10n.adminText('production.move.not_unassigned'),
        icon: Icons.warning_amber_rounded,
        tone: AdminTopNoticeTone.error,
      );
      return;
    }
    final orderIds = _productionMapOrderIdSet(orders);
    _clearMoveDragState();
    try {
      final saved = await _saveProductionMapDefinitions(convertedMaps);
      if (!mounted) {
        return;
      }
      final savedById = _savedProductionMapOrdersByIdOrThrow(
        saved: saved,
        expectedOrderIds: orderIds,
        incompleteMessage: context.l10n.adminText(
          'production.move.return_incomplete',
        ),
      );
      _applySavedMoveOrders(orderIds: orderIds, savedById: savedById);
      showAdminTopNotice(
        context,
        _returnOrdersToUnassignedSuccessText(context.l10n, orders.length),
        tone: AdminTopNoticeTone.success,
      );
    } catch (error) {
      await _resyncAfterMoveActionError(
        error,
        context.l10n.adminText('production.move.return_failed'),
      );
    }
  }

  Future<void> _assignAlternativeOrdersToApparatus({
    required List<ProductionMapSaved> orders,
    required AdminApparatus apparatus,
  }) async {
    if (widget.readOnly || _salesManager || orders.isEmpty) {
      return;
    }
    final blocked = orders.any(
      (order) => !_isAlternativeOrderForApparatus(order, apparatus),
    );
    if (blocked) {
      showAdminTopNotice(
        context,
        context.l10n.adminText('production.move.invalid_target'),
        icon: Icons.warning_amber_rounded,
        tone: AdminTopNoticeTone.error,
      );
      return;
    }
    final orderIds = _productionMapOrderIdSet(orders);
    _clearMoveDragState();
    try {
      final assignedMaps = _assignAlternativeMapsToApparatus(
        orders: orders,
        apparatus: apparatus,
      );
      final saved = await _saveProductionMapDefinitions(assignedMaps);
      if (!mounted) {
        return;
      }
      final savedById = _savedProductionMapOrdersByIdOrThrow(
        saved: saved,
        expectedOrderIds: orderIds,
        incompleteMessage: context.l10n.adminText(
          'production.move.assign_incomplete',
        ),
      );
      _applySavedMoveOrders(orderIds: orderIds, savedById: savedById);
      showAdminTopNotice(
        context,
        _assignAlternativeOrdersSuccessText(context.l10n, orders.length),
        tone: AdminTopNoticeTone.success,
      );
    } catch (error) {
      await _resyncAfterMoveActionError(
        error,
        context.l10n.adminText('production.move.assign_failed'),
      );
    }
  }

  Future<void> _pickMoveApparatus({required bool top}) async {
    final anchor = top ? _moveBottomApparatus : _moveTopApparatus;
    final pickerApparatus = _movePickerApparatusOptions(anchor);
    final unassignedOrderCount =
        anchor == null || _isMoveUnassignedApparatus(anchor)
            ? 0
            : _alternativeOrdersForApparatus(anchor).length;
    final selected = top ? _moveTopApparatus : _moveBottomApparatus;
    final l10n = context.l10n;
    final picked = await showWorkMapApparatusPicker<AdminApparatus>(
      context: context,
      options: [
        if (anchor != null && !_isMoveUnassignedApparatus(anchor))
          _moveUnassignedApparatus,
        ...pickerApparatus,
      ],
      optionTitle: (apparatus) => _isMoveUnassignedApparatus(apparatus)
          ? l10n.productionText('worker.queue.filter.unselected')
          : apparatus.name.trim(),
      optionSubtitle: _adminPaging
          ? null
          : (apparatus) => l10n.productionText(
                'worker.queue.orders_count',
                values: {
                  'count': _isMoveUnassignedApparatus(apparatus)
                      ? unassignedOrderCount
                      : _ordersForApparatus(apparatus).length,
                },
              ),
      isSelected: (apparatus) => selected?.id == apparatus.id,
    );
    if (picked == null || !mounted) {
      return;
    }
    _updateScreenState(() {
      if (top) {
        _moveTopApparatus = picked;
      } else {
        _moveBottomApparatus = picked;
      }
      if (_adminPaging) _selectedMoveOrderIds.clear();
    });
    if (_adminPaging) {
      _configureAdminWarmMovePages();
      unawaited(_ensureAdminModule(_OpenedOrderModule.move, refresh: true));
    }
  }

  List<AdminApparatus> _movePickerApparatusOptions(
    AdminApparatus? oppositeApparatus,
  ) {
    return _movePickerApparatusOptionsForList(
      apparatus: _apparatus,
      oppositeApparatus: oppositeApparatus,
    );
  }

  List<ProductionMapSaved> _alternativeOrdersForApparatus(
    AdminApparatus apparatus,
  ) {
    return _alternativeOrdersForApparatusList(
      orders: _orders,
      apparatus: apparatus,
    );
  }
}
