part of '../mobile_api.dart';

class RawSplitResync implements Exception {
  const RawSplitResync();
}

Map<String, String> workerWindowQuery(int limit, String search,
        [String? warehouse]) =>
    {
      'queue_limit': '$limit',
      if (search.trim().isNotEmpty)
        'queue_search': String.fromCharCodes(search.trim().runes.take(120)),
      if (warehouse != null) 'warehouse': warehouse,
    };

class CuttingWorkerSnapshot {
  CuttingWorkerSnapshot.fromJson(Map<String, dynamic> data)
      : epoch = data['epoch'] as String? ?? '',
        scope = data['scope'] as String? ?? '',
        revision = data['rev'] as int? ?? -1,
        jobs = _jobs(data['queue'] ?? data['jobs']),
        history = _jobs(data['history'] ?? const []),
        warehouses = [
          for (final row in data['warehouses'] as List? ?? const [])
            PreparationCuttingWarehouse.fromJson(row as Map<String, dynamic>)
        ];
  CuttingWorkerSnapshot._(
      CuttingWorkerSnapshot previous, this.jobs, this.history, this.revision)
      : epoch = previous.epoch,
        scope = previous.scope,
        warehouses = previous.warehouses;
  static List<PreparationCuttingJob> _jobs(Object? rows) => [
        for (final row in rows as List)
          PreparationCuttingJob.fromJson(row as Map<String, dynamic>)
      ];
  final String epoch, scope;
  final int revision;
  final List<PreparationCuttingJob> jobs, history;
  final List<PreparationCuttingWarehouse> warehouses;
  bool get supportsDelta =>
      epoch.isNotEmpty && scope.isNotEmpty && revision >= 0;

  Map<String, dynamic> toCache() => {
        'epoch': epoch,
        'scope': scope,
        'rev': revision,
        'queue': [for (final job in jobs) job.wire],
        'history': [for (final job in history) job.wire],
        'warehouses': [
          for (final w in warehouses) {'id': w.id, 'name': w.name}
        ],
      };

  CuttingWorkerSnapshot applyLiveEvent(Map<String, dynamic> event) =>
      _applyWorkerDelta(
          this,
          event,
          epoch,
          scope,
          revision,
          supportsDelta,
          jobs,
          history,
          (row) => '${row.id}',
          (row) => '${row.id}',
          PreparationCuttingJob.fromJson,
          PreparationCuttingJob.fromJson,
          (jobs, history, rev) =>
              CuttingWorkerSnapshot._(this, jobs, history, rev));
}

extension RawSplitLive on MobileApi {
  Stream<RawSplitSnapshot> rawSplitLive(RawSplitSnapshot baseline,
          {Map<String, String> window = const {}}) =>
      _workerListLive(
          '/v1/mobile/raw-material-split/live',
          baseline,
          window,
          baseline.supportsDelta,
          baseline.epoch,
          baseline.scope,
          baseline.revision,
          (snapshot, event) => snapshot.applyLiveEvent(event));

  Stream<RawSplitSnapshot> preparationRezkaSequenceLive(
      String machine, RawSplitSnapshot baseline) =>
      _workerListLive(
          '/v1/mobile/preparation/cutting/live',
          baseline,
          {'apparatus_id': machine},
          baseline.supportsDelta,
          baseline.epoch,
          baseline.scope,
          baseline.revision,
          (snapshot, event) => snapshot.applyLiveEvent(event),
          role: UserRole.tayyorlovMasteri);

  Stream<CuttingWorkerSnapshot> cuttingWorkerLive(
          CuttingWorkerSnapshot baseline, Map<String, String> window) =>
      _workerListLive(
          '/v1/mobile/preparation/cutting/live',
          baseline,
          window,
          baseline.supportsDelta,
          baseline.epoch,
          baseline.scope,
          baseline.revision,
          (snapshot, event) => snapshot.applyLiveEvent(event));

  Stream<T> _workerListLive<T>(
      String path,
      T baseline,
      Map<String, String> window,
      bool supportsDelta,
      String epoch,
      String scope,
      int revision,
      T Function(T, Map<String, dynamic>) apply,
      {UserRole role = UserRole.tayyorlovIshchisi}) {
    var current = baseline;
    return _productionMapDecodedLive(() {
      if (AppSession.instance.operationalProfile?.role != role ||
          !supportsDelta) {
        throw const MobileApiException(
            code: 'forbidden', message: 'Rezka navbati yopiq', statusCode: 403);
      }
      return privateLiveUri(path, {
        ...window,
        'epoch': epoch,
        'scope': scope,
        'rev': revision.toString(),
      });
    }, (event) {
      try {
        return current = apply(current, event);
      } on MobileApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) rethrow;
        throw const RawSplitResync();
      } catch (_) {
        throw const RawSplitResync();
      }
    });
  }
}

extension RawSplitDelta on RawSplitSnapshot {
  Map<String, dynamic> toCache() => {
        'epoch': epoch,
        'scope': scope,
        'rev': revision,
        'warehouses': warehouses,
        'apparatus': apparatus,
        'apparatus_name': apparatusName,
        'queue': [for (final row in queue!) row.wire],
        'history': [
          for (final row in history) row.wire,
          for (final row in metalayzerHistory) row.wire,
        ],
      };
  RawSplitSnapshot applyLiveEvent(Map<String, dynamic> event) {
    if (!supportsDelta) throw const RawSplitResync();
    if (isMetalayzer) {
      return _applyWorkerDelta(
          this, event, epoch, scope, revision, supportsDelta, queue!, metalayzerHistory,
          (row) => row.stockId, (row) => row.stockId,
          RawSplitRoll.metalayzerRow,
          (row) => RawSplitRoll.metalayzerRow(row, marked: true),
          (queue, marked, rev) => RawSplitSnapshot.updated(this,
              revision: rev, queue: queue, history: const [], metalayzerHistory: marked));
    }
    return _applyWorkerDelta(
        this,
        event,
        epoch,
        scope,
        revision,
        supportsDelta,
        queue!,
        history,
        (row) => row.stockId,
        (row) => row.id,
        RawSplitRoll.fromJson,
        RawSplitResult.fromJson,
        (queue, history, rev) => RawSplitSnapshot.updated(this,
            revision: rev, queue: queue, history: history));
  }
}

S _applyWorkerDelta<S, Q, H>(
    S current,
    Map<String, dynamic> event,
    String epoch,
    String scope,
    int revision,
    bool supportsDelta,
    List<Q> queue,
    List<H> history,
    String Function(Q) queueId,
    String Function(H) historyId,
    Q Function(Map<String, dynamic>) decodeQueue,
    H Function(Map<String, dynamic>) decodeHistory,
    S Function(List<Q>, List<H>, int) updated) {
  if (event['status'] == 401 || event['status'] == 403) {
    throw MobileApiException(
        code: 'raw_split_live_denied',
        message: 'Rezka navbati yopiq',
        statusCode: event['status'] as int);
  }
  if (!supportsDelta || event['protocol'] != 'state_delta_v2') {
    throw const RawSplitResync();
  }
  if (event['type'] == 'state_ready') {
    final ready = AdminProductionMapLiveStateReady.fromJson(event);
    if (!ready.resync &&
        ready.recovered &&
        ready.epoch == epoch &&
        ready.scope == scope &&
        ready.revision == revision) {
      return current;
    }
    throw const RawSplitResync();
  }
  if (event['type'] != 'state_delta') throw const RawSplitResync();
  final delta = AdminProductionMapLiveStateDelta._decode(event,
      fields: const {'queue', 'history', 'sequences'});
  if (delta.epoch != epoch ||
      delta.scope != scope ||
      delta.baseRevision != revision ||
      delta.revision <= revision) {
    throw const RawSplitResync();
  }
  final orders = _applyProductionMapSequencePatch({
    'queue': queue.map(queueId).toList(),
    'history': history.map(historyId).toList(),
  }, delta.patch['sequences'], compact: true);
  if (orders.length != 2) throw const RawSplitResync();

  List<T> update<T>(String field, List<T> before, String Function(T) id,
      T Function(Map<String, dynamic>) decode) {
    final ids = orders[field];
    final rows = _applyProductionMapFieldPatch<T>(
        {for (final row in before) id(row): row},
        delta.patch[field],
        (value) => decode(_productionMapPatchObject(value)));
    if (ids == null ||
        rows.length != ids.length ||
        ids.toSet().length != ids.length ||
        ids.any((key) => !rows.containsKey(key) || id(rows[key] as T) != key)) {
      throw const RawSplitResync();
    }
    return [for (final key in ids) rows[key] as T];
  }

  return updated(update('queue', queue, queueId, decodeQueue),
      update('history', history, historyId, decodeHistory), delta.revision);
}
