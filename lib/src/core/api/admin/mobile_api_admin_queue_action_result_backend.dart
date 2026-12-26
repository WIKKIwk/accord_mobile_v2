part of '../mobile_api.dart';

extension MobileApiAdminQueueActionResultBackend on MobileApi {
  Future<AdminApparatusQueueActionResult>
      _adminApparatusQueueActionResultBackend({
    required String apparatus,
    required String orderId,
    required String action,
    bool includeControl = false,
    String materialBarcode = '',
    List<String> materialBarcodes = const [],
    String qolipCode = '',
    List<String> qolipCodes = const [],
    AdminQolipAutomaticConfirmation? qolipConfirmation,
    double? producedQty,
    double? grossQty,
    double? bobinaKg,
    double? diameter,
    double? returnInkKg,
    double? laminationPrintLeftoverRolls,
    double? laminationFilmLeftoverRolls,
    double? rezkaBosmaWaste,
    double? rezkaLaminationWaste,
    double? rezkaEdgeWaste,
    double? totalWaste,
    double? finishedGoodsKg,
    double? finishedGoodsMeter,
    List<Map<String, dynamic>> rezkaFrames = const [],
    int? rezkaRecordFrameIndex,
    String pauseId = '',
    String rollCycleId = '',
    String rezkaOutputCycle = '',
    String rezkaExpectedEpoch = '',
    List<int> rezkaExpectedKadrCounts = const [],
    String outputPaddonCode = '',
    String printPreflightHoldId = '',
    String uom = '',
    String qrPayload = '',
    String progressBatchId = '',
    String customerName = '',
    String driverUrl = '',
    PrintTransport printTransport = PrintTransport.wifi,
    String printer = '',
    String printMode = '',
    String completionRequestNote = '',
    List<ReturnedPaintItemInput> returnedPaintItems = const [],
    String returnedPaintImageId = '',
    bool fullCompletionReportRequired = false,
    bool completeWithoutOutput = false,
    bool workerHandoff = false,
    bool removeRollFromApparatus = false,
    String freezeRequestId = '',
    bool freezeWithIssue = false,
    String issueNote = '',
    required String trimmedIssueNote,
  }) async {
    final trimmedBarcode = materialBarcode.trim();
    final trimmedQolipCode = qolipCode.trim();
    final trimmedQolipCodes = <String>[];
    for (final code in qolipCodes) {
      final trimmed = code.trim();
      if (trimmed.isEmpty ||
          trimmedQolipCodes.any(
            (existing) => existing.toLowerCase() == trimmed.toLowerCase(),
          )) {
        continue;
      }
      trimmedQolipCodes.add(trimmed);
    }
    final trimmedBarcodes = [
      for (final barcode in materialBarcodes)
        if (barcode.trim().isNotEmpty) barcode.trim(),
    ];
    final trimmedDriverUrl = driverUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final trimmedCompletionRequestNote = completionRequestNote.trim();
    // Bind retries to the pause shown to this actor, including after a
    // process restart. Never fetch a newer pause for a pending action.
    final resume = action == 'resume' &&
        pauseId.isNotEmpty &&
        !orderId.startsWith('training-');
    final resumeScope = resume ? currentSessionReadScope() : null;
    final actor = AppSession.instance.operationalProfile;
    final resumeOperation = resume
        ? sha256
            .convert(utf8.encode(jsonEncode([
              'resume-v1',
              MobileApi.baseUrl,
              actor?.role.name,
              actor?.ref,
              apparatus,
              orderId,
              pauseId,
            ])))
            .toString()
        : null;
    void checkResumeScope() {
      if (resumeScope != null && resumeScope != currentSessionReadScope()) {
        throw const MobileApiException(
            code: 'resume_pause_changed', message: '');
      }
    }

    final guarded = rollCycleId.isNotEmpty &&
        const {'pause', 'detach_roll', 'roll_complete'}.contains(action) &&
        rezkaRecordFrameIndex == null &&
        freezeRequestId.isEmpty &&
        !freezeWithIssue &&
        !workerHandoff &&
        !removeRollFromApparatus &&
        !orderId.startsWith('training-');
    final pending = guarded
        ? await _PendingRoll.remember(apparatus, orderId, rollCycleId)
        : null;
    Future<http.Response> send() {
      checkResumeScope();
      pending?.checkScope();
      return _post(
        Uri.parse(
            '${MobileApi.baseUrl}/v1/mobile/admin/production-maps/queue-action'),
        headers: _headers(requireToken())
          ..['Content-Type'] = 'application/json',
        body: jsonEncode({
          'apparatus': apparatus,
          'order_id': orderId,
          'action': action,
          if (resumeOperation != null) ...{
            'pause_id': pauseId,
            'operation_id': resumeOperation,
          },
          if (pending != null) ...{
            'roll_cycle_id': rollCycleId,
            'operation_id': pending.operation,
          },
          if (includeControl) 'include_control': true,
          if (outputPaddonCode.trim().isNotEmpty)
            'output_paddon_code': outputPaddonCode.trim(),
          if (printPreflightHoldId.trim().isNotEmpty)
            'print_preflight_hold_id': printPreflightHoldId.trim(),
          if (completeWithoutOutput) 'complete_without_output': true,
          if (freezeWithIssue) 'freeze_with_issue': true,
          if (freezeWithIssue) 'issue_note': trimmedIssueNote,
          if (freezeRequestId.trim().isNotEmpty)
            'freeze_request_id': freezeRequestId.trim(),
          if (trimmedBarcodes.isNotEmpty) 'material_barcodes': trimmedBarcodes,
          if (trimmedBarcodes.isEmpty && trimmedBarcode.isNotEmpty)
            'material_barcode': trimmedBarcode,
          if (trimmedQolipCodes.isNotEmpty) 'qolip_codes': trimmedQolipCodes,
          if (trimmedQolipCodes.isEmpty && trimmedQolipCode.isNotEmpty)
            'qolip_code': trimmedQolipCode,
          if (qolipConfirmation != null)
            'qolip_confirmation': qolipConfirmation.toJson(),
          if (producedQty != null) 'produced_qty': producedQty,
          if (grossQty != null) 'gross_qty': grossQty,
          if (bobinaKg != null) 'bobina_kg': bobinaKg,
          if (diameter != null) 'diameter': diameter,
          if (returnInkKg != null) 'return_ink_kg': returnInkKg,
          if (laminationPrintLeftoverRolls != null)
            'lamination_print_leftover_rolls': laminationPrintLeftoverRolls,
          if (laminationFilmLeftoverRolls != null)
            'lamination_film_leftover_rolls': laminationFilmLeftoverRolls,
          if (rezkaBosmaWaste != null) 'rezka_bosma_waste': rezkaBosmaWaste,
          if (rezkaLaminationWaste != null)
            'rezka_lamination_waste': rezkaLaminationWaste,
          if (rezkaEdgeWaste != null) 'rezka_edge_waste': rezkaEdgeWaste,
          if (totalWaste != null) 'total_waste': totalWaste,
          if (finishedGoodsKg != null) 'finished_goods_kg': finishedGoodsKg,
          if (finishedGoodsMeter != null)
            'finished_goods_meter': finishedGoodsMeter,
          if (rezkaFrames.isNotEmpty) 'rezka_frames': rezkaFrames,
          if (rezkaRecordFrameIndex != null)
            'rezka_record_frame_index': rezkaRecordFrameIndex,
          if (rezkaOutputCycle.isNotEmpty)
            'rezka_output_cycle': rezkaOutputCycle,
          if (rezkaExpectedEpoch.isNotEmpty)
            'rezka_expected_epoch': rezkaExpectedEpoch,
          if (rezkaExpectedKadrCounts.isNotEmpty)
            'rezka_expected_kadr_counts': rezkaExpectedKadrCounts,
          if (uom.trim().isNotEmpty) 'uom': uom.trim(),
          if (qrPayload.trim().isNotEmpty) 'qr_payload': qrPayload.trim(),
          if (progressBatchId.trim().isNotEmpty)
            'progress_batch_id': progressBatchId.trim(),
          if (customerName.trim().isNotEmpty)
            'customer_name': customerName.trim(),
          if (trimmedDriverUrl.isNotEmpty) 'driver_url': trimmedDriverUrl,
          if (printTransport.isLocal)
            'print_transport': printTransport.clientApiValue,
          if (printer.trim().isNotEmpty) 'printer': printer.trim(),
          if (printMode.trim().isNotEmpty) 'print_mode': printMode.trim(),
          if (trimmedCompletionRequestNote.isNotEmpty)
            'completion_request_note': trimmedCompletionRequestNote,
          if (fullCompletionReportRequired)
            'full_completion_report_required': true,
          if (workerHandoff) 'worker_handoff': true,
          if (removeRollFromApparatus) 'remove_roll_from_apparatus': true,
          if (returnedPaintItems.isNotEmpty)
            'returned_paint_items': returnedPaintItems
                .map((item) => item.toJson())
                .toList(growable: false),
          if (returnedPaintImageId.trim().isNotEmpty)
            'returned_paint_image_id': returnedPaintImageId.trim(),
        }),
      );
    }

    final response = await _sendAuthorized(send);
    checkResumeScope();
    pending?.checkScope();
    if (response.statusCode != 200) {
      throw _adminProductionMapException(response, 'queue_action_not_allowed');
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (pending != null) await pending.acknowledge(payload['roll_receipt']);
    pending?.checkScope();
    final revision = payload['rev'] is int && (payload['rev'] as int) >= 0
        ? payload['rev'] as int
        : null;
    final epoch =
        payload['epoch'] is String ? (payload['epoch'] as String).trim() : '';
    final raw = payload['states'];
    final rawOrderControl = payload['order_control'];
    final orderControl = rawOrderControl is Map
        ? AdminOrderControlState.fromRaw(rawOrderControl['state'])
        : null;
    final orderStatus = AdminProductionOrderStatusDetail.fromJson(
      payload['order_status'],
    );
    if (raw is! Map) {
      return AdminApparatusQueueActionResult(
        states: const {},
        orderStatus: orderStatus,
        hasOrderStatus: payload['order_status'] is Map,
        orderControl: orderControl,
      );
    }
    final progressRaw = payload['progress_batch'];
    final progressBatches = <AdminProgressBatch>[
      if (payload['progress_batches'] is List)
        for (final item in payload['progress_batches'] as List)
          if (item is Map)
            AdminProgressBatch.fromJson(item.cast<String, dynamic>()),
    ];
    final requestRaw = payload['completion_request'];
    final printRaw = payload['print'];
    final legacyProgressBatch = progressRaw is Map
        ? AdminProgressBatch.fromJson(progressRaw.cast<String, dynamic>())
        : (progressBatches.isEmpty ? null : progressBatches.first);
    final completedAtByQr = <String, int>{
      for (final batch in [
        ...progressBatches,
        if (legacyProgressBatch != null) legacyProgressBatch,
      ])
        if (batch.completedAtUnix > 0)
          batch.qrPayload.trim().toLowerCase(): batch.completedAtUnix,
    };
    UsbRpsPrintRequest parsePrintJob(Map rawPrint) {
      final json = rawPrint.cast<String, dynamic>();
      final qr = (json['epc'] ?? json['qr_payload'])
              ?.toString()
              .trim()
              .toLowerCase() ??
          '';
      return UsbRpsPrintRequest.fromPrintJson(
        json,
        completedAtUnix: completedAtByQr[qr] ?? 0,
      );
    }

    final parsedPrintJobs = <UsbRpsPrintRequest>[
      if (payload['prints'] is List)
        for (final item in payload['prints'] as List)
          if (item is Map && item['ok'] == true) parsePrintJob(item),
    ];
    final trainingLocalPrintJobs = orderId.trim().startsWith('training-') &&
            printTransport.isLocal &&
            parsedPrintJobs.isEmpty
        ? _testModeProgressPrintJobs(
            batches: progressBatches,
            printer: printer,
            printMode: printMode,
            customerName: customerName,
          )
        : const <UsbRpsPrintRequest>[];
    final printJobs = <UsbRpsPrintRequest>[
      ...parsedPrintJobs,
      ...trainingLocalPrintJobs,
    ];
    final legacyPrintJob = printRaw is Map && printRaw['ok'] == true
        ? parsePrintJob(printRaw)
        : (printJobs.isEmpty ? null : printJobs.first);
    final parsedStates = <String, String>{
      for (final entry in raw.entries)
        entry.key.toString(): entry.value.toString(),
    };
    return AdminApparatusQueueActionResult(
      states: Map<String, String>.unmodifiable(parsedStates),
      revision: revision,
      epoch: epoch,
      controlState: AdminPrintPreflightControlState.tryFromJson(
        payload['control_state'],
      ),
      workActivity:
          AdminQueueWorkActivity.tryFromJson(payload['work_activity']),
      hasWorkActivity: payload.containsKey('work_activity'),
      orderStatus: orderStatus,
      hasOrderStatus: payload['order_status'] is Map,
      orderControl: orderControl,
      progressBatch: legacyProgressBatch,
      progressBatches: progressBatches,
      rezkaFrameAlreadySaved: payload['rezka_frame_result'] == 'already_saved',
      rezkaOutputReport: payload['session'] is Map
          ? AdminRezkaOutputReport.fromSession(payload['session'] as Map)
          : null,
      completionRequest: requestRaw is Map
          ? AdminCompletionRequestNotification.fromJson(
              requestRaw.cast<String, dynamic>(),
            )
          : null,
      printJob: legacyPrintJob,
      printJobs: printJobs,
    );
  }
}

// One physical roll can be detached only once. The key is reproducible even
// after process death or a lost acknowledgement. Never queue measurements
// for automatic submission against a later cycle or a different account.
class _PendingRoll {
  const _PendingRoll(
      this.scope, this.key, this.operation, this.cycle, this.prefs);

  final String scope;
  final String key;
  final String operation;
  final String cycle;
  final SharedPreferences prefs;

  static Future<_PendingRoll> remember(
    String apparatus,
    String order,
    String cycle,
  ) async {
    final scope = currentSessionReadScope();
    final actor = AppSession.instance.operationalProfile;
    String digest(List<String> fields) =>
        sha256.convert(utf8.encode(jsonEncode(fields))).toString();
    final station = digest([
      MobileApi.baseUrl,
      actor?.role.name ?? '',
      actor?.ref ?? '',
      apparatus,
      order
    ]);
    final key = 'pending_roll.$station';
    final operation = digest(['roll-v1', station, cycle]);
    final prefs = await SharedPreferences.getInstance();
    final pending = _PendingRoll(scope, key, operation, cycle, prefs);
    pending.checkScope();
    if (prefs.getString(key) != operation &&
        !await prefs.setString(key, operation)) {
      throw const MobileApiException(code: 'roll_cycle_conflict', message: '');
    }
    return pending;
  }

  void checkScope() {
    if (scope != currentSessionReadScope()) {
      throw const MobileApiException(code: 'roll_cycle_conflict', message: '');
    }
  }

  Future<void> acknowledge(Object? receipt) async {
    if (receipt is Map &&
        receipt['operation_id'] == operation &&
        receipt['cycle_id'] == cycle &&
        prefs.getString(key) == operation) {
      await prefs.remove(key);
    }
  }
}
