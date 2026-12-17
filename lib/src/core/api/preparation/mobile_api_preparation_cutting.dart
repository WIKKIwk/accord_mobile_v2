part of '../mobile_api.dart';

extension MobileApiPreparationCutting on MobileApi {
  Future<PreparationCuttingJob> preparationSubmitCutting(
      Map<String, Object?> plan) async {
    final response = await _preparationSettingsRequest(
      'cutting/submit',
      method: 'POST',
      settings: plan,
    );
    return _preparationCuttingJob(response);
  }

  Future<CuttingWorkerSnapshot> preparationCuttingQueue({Map<String,String> window=const {}}) async =>
    CuttingWorkerSnapshot.fromJson(await _preparationSettingsRequest(
        'cutting/queue', worker:true, query:window));

  Future<List<PreparationCuttingJob>> preparationCuttingHistory({
    required int limit,
    required String search,
  }) async =>
      _preparationCuttingJobs(await _preparationSettingsRequest(
        'cutting/history',
        query: {'limit': '$limit', if (search.isNotEmpty) 'q': search},
        worker: true,
      ));

  Future<GScaleMaterialReceiptPrintResponse> preparationCuttingRollLabel(
    int jobId, {
    required String barcode,
    required String printer,
    required String printMode,
  }) async =>
      GScaleMaterialReceiptPrintResponse.fromJson(
        await _preparationSettingsRequest(
          'cutting/queue/$jobId/label',
          method: 'POST',
          settings: {
            'barcode': barcode,
            'printer': printer,
            'print_mode': printMode,
          },
          worker: true,
        ),
      );

  Future<PreparationWorkMap> preparationWorkMap() async => _preparationWorkMap(
      await _preparationSettingsRequest('cutting/work-map'));

  Stream<PreparationWorkMap> preparationCuttingLive() {
    var revision = 0;
    var jobs = <int, PreparationCuttingJob>{};
    return _productionMapDecodedLive(
      () => privateLiveUri('/v1/mobile/preparation/cutting/live', const {}),
      (event) {
        final type = event['type'];
        if (type == 'error') {
          throw MobileApiException(
            code: 'cutting_live_denied',
            message: 'Tayyorlov jamoasi navbati mavjud emas.',
            statusCode: event['status'] as int?,
          );
        }
        final next = event['revision'];
        if (next != revision + 1 ||
            (revision == 0
                ? type != 'snapshot'
                : type != 'delta' || event['base_revision'] != revision)) {
          throw const FormatException('Invalid cutting queue revision');
        }
        final rows = _preparationCuttingJobs(event);
        final List<int> ids;
        if (type == 'snapshot') {
          ids = rows.map((job) => job.id).toList(growable: false);
        } else if (event['sequence_edit'] case final edit?) {
          ids = sequence_delta
              .applySequenceEdit(
                  jobs.keys.map((id) => '$id').toList(growable: false), edit)
              .map(int.parse)
              .toList(growable: false);
        } else if (event['ids'] case final List order) {
          ids = order.cast<String>().map(int.parse).toList(growable: false);
        } else {
          ids = jobs.keys.toList(growable: false);
        }
        final updated = {...jobs, for (final row in rows) row.id: row};
        final visible = ids.toSet();
        if (visible.length != ids.length ||
            ids.any((id) => !updated.containsKey(id)) ||
            rows.any((row) => !visible.contains(row.id))) {
          throw const FormatException('Invalid cutting queue rows');
        }
        jobs = {for (final id in ids) id: updated[id]!};
        revision = next as int;
        return (
          jobs: jobs.values.toList(growable: false),
          version: event['sequence_version'] as String
        );
      },
    );
  }

  Future<PreparationCuttingJob> preparationControlCutting(
          PreparationCuttingJob job, String action,
          {String? reason}) async =>
      _preparationCuttingJob(await _preparationSettingsRequest(
        'cutting/work-map/${job.id}/control',
        method: 'POST',
        settings: {
          'revision': job.revision,
          'action': action,
          if (reason != null) 'reason': reason,
        },
      ));

  Future<PreparationCuttingJob> preparationReplaceCuttingSeriyo(
    PreparationCuttingJob job,
    String from,
    String to,
  ) async =>
      _preparationCuttingJob(await _preparationSettingsRequest(
        'cutting/work-map/${job.id}/seriyo',
        method: 'POST',
        settings: {
          'revision': job.revision,
          'from': from,
          'to': to,
        },
      ));

  Future<PreparationCuttingJob> preparationCuttingEditSource(int jobId) async =>
      _preparationCuttingJob(
          await _preparationSettingsRequest('cutting/work-map/$jobId/edit'));

  Future<PreparationCuttingJob> preparationSaveCuttingEdit(
    PreparationCuttingJob source,
    Map<String, Object?> plan,
  ) async {
    final signature = sha256
        .convert(utf8.encode(jsonEncode([source.id, source.revision, plan])));
    return _preparationCuttingJob(await _preparationSettingsRequest(
      'cutting/work-map/${source.id}/edit',
      settings: {
        'revision': source.revision,
        'plan': {...plan, 'request_id': 'edit-$signature'},
      },
    ));
  }

  Future<void> preparationSetLegacyCuttingWarehouse(
    PreparationCuttingJob job,
    String warehouse,
  ) async {
    await _preparationSettingsRequest(
      'cutting/work-map/${job.id}/edit',
      method: 'PATCH',
      settings: {'revision': job.revision, 'warehouse': warehouse},
    );
  }

  Future<RawSplitSnapshot> preparationRezkaSequence(String machine) async {
    final data = await _preparationSettingsRequest('rezka-sequence',
        query: {'apparatus_id': machine});
    final snapshot = RawSplitSnapshot.fromJson(data);
    if (data['apparatus_id'] != machine || !snapshot.supportsDelta) {
      throw const FormatException('Rezka navbati o‘zgardi');
    }
    return snapshot;
  }

  Future<void> preparationMoveRezkaSequence({
    required String machine,
    required List<RawSplitRoll> baseline,
    required String stockId,
    required String? beforeId,
  }) async {
    final version = sha256.convert(utf8.encode(jsonEncode([
      machine,
      [
        for (final row in baseline)
          [row.stockId, row.revision, row.startedAt != null, row.paused],
      ],
    ])));
    final result = await _preparationSettingsRequest('rezka-sequence',
        method: 'POST',
        settings: {
          'apparatus_id': machine,
          'expected_version': version.toString(),
          'stock_id': stockId,
          'before_id': beforeId,
          'request_id': newPreparationRequestId(),
        });
    if (result['ok'] != true) {
      throw const FormatException('Rezka navbatini saqlab bo‘lmadi');
    }
  }

  Future<PreparationWorkMap> preparationMoveCuttingSequence({
    required String version,
    required int jobId,
    required int? beforeId,
  }) async =>
      _preparationWorkMap(await _preparationSettingsRequest(
        'cutting/work-map/sequence',
        method: 'POST',
        settings: {
          'sequence_version': version,
          'job_id': jobId,
          'before_id': beforeId,
        },
      ));

  Future<({List<PreparationCuttingJob> jobs, int? nextBeforeId})>
      preparationCompletedCuttingWork(
          {String search = '', int? beforeId}) async {
    final path = Uri(path: 'cutting/work-map/completed', queryParameters: {
      if (search.isNotEmpty) 'q': search,
      if (beforeId != null) 'before_id': '$beforeId',
    });
    final response = await _preparationSettingsRequest(path.toString());
    return (
      jobs: _preparationCuttingJobs(response),
      nextBeforeId: response['next_before_id'] as int?,
    );
  }

  Future<PreparationDailyWork> preparationCuttingDaily({String? date}) async {
    final scope = currentSessionReadScope();
    final query = date == null ? '' : '?date=${Uri.encodeQueryComponent(date)}';
    final response =
        await _preparationSettingsRequest('cutting/daily$query', worker: true);
    final day = response['date'] as String;
    // Earlier servers only return cutting jobs, even for assigned split workers.
    if (!response.containsKey('splits') && !response.containsKey('apparatus')) {
      final workspace = await preparationWorkerApparatus();
      if (scope != currentSessionReadScope()) {
        throw StateError('Akkaunt o‘zgargan');
      }
      if (workspace != null &&
          workspace != PreparationWorkerApparatus.preparation) {
        final snapshot = await rawSplitSnapshot();
        if (scope != currentSessionReadScope()) {
          throw StateError('Akkaunt o‘zgargan');
        }
        return (
          date: day,
          apparatus: workspace,
          jobs: const <PreparationCuttingJob>[],
          splits: _dailySplitHistory(
              snapshot.history, workspace, DateTime.parse(day)),
        );
      }
    }
    return (
      date: day,
      apparatus: PreparationWorkerApparatus.fromJson(response['apparatus']),
      jobs: _preparationCuttingJobs(response),
      splits: [
        for (final item in response['splits'] as List? ?? const [])
          RawSplitResult.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  Future<
          ({
            PreparationCuttingJob job,
            GScaleMaterialReceiptPrintResponse? label,
          })>
      preparationCuttingAction(int jobId, Map<String, Object?> command) async {
    final response = await _preparationSettingsRequest(
      'cutting/queue/$jobId/action',
      method: 'POST',
      settings: command,
      worker: true,
    );
    final printData = response['print'] as Map<String, dynamic>?;
    return (
      job: _preparationCuttingJob(response),
      label: printData == null
          ? null
          : GScaleMaterialReceiptPrintResponse.fromJson(printData),
    );
  }
}

PreparationWorkMap _preparationWorkMap(Map<String, dynamic> response) => (
      jobs: _preparationCuttingJobs(response),
      version: response['sequence_version'] as String,
    );

PreparationCuttingJob _preparationCuttingJob(Map<String, dynamic> response) =>
    PreparationCuttingJob.fromJson(response['job'] as Map<String, dynamic>);

List<RawSplitResult> _dailySplitHistory(List<RawSplitResult> history,
    PreparationWorkerApparatus workspace, DateTime day) {
  final range = productionDayRange(day);
  final machine = 'preparation:rezka:${workspace.name}';
  int timestamp(RawSplitResult split) =>
      DateTime.parse(split.createdAt ?? '').millisecondsSinceEpoch ~/ 1000;
  // The snapshot has at most the 100 newest results across both machines.
  // Never report a day that might extend beyond that window as complete.
  if (history.length >= 100 && timestamp(history.last) >= range.from) {
    throw const MobileApiException(
      code: 'daily_split_history_incomplete',
      message: 'Kunlik hisob uchun serverdagi tarix yetarli emas.',
    );
  }
  return history.where((split) {
    if (split.apparatus != machine) return false;
    final time = timestamp(split);
    return time >= range.from && time < range.until;
  }).toList(growable: false);
}

typedef PreparationDailyWork = ({
  String date,
  PreparationWorkerApparatus? apparatus,
  List<PreparationCuttingJob> jobs,
  List<RawSplitResult> splits,
});

List<PreparationCuttingJob> _preparationCuttingJobs(
        Map<String, dynamic> response) =>
    (response['jobs'] as List)
        .map((job) =>
            PreparationCuttingJob.fromJson(job as Map<String, dynamic>))
        .toList();
