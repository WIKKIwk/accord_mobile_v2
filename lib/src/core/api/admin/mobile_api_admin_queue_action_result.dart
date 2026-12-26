part of '../mobile_api.dart';

extension MobileApiAdminQueueActionResult on MobileApi {
  Future<AdminApparatusQueueActionResult> adminApparatusQueueActionResult({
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
  }) async {
    final requestScope = rollCycleId.isNotEmpty ||
            (action == 'resume' && pauseId.isNotEmpty)
        ? currentSessionReadScope()
        : null;
    final normalizedApparatusId = apparatus.trim();
    if (qolipConfirmation != null) {
      qolipConfirmation.toJson();
      if (!const {'start', 'resume'}.contains(action) ||
          qolipCode.trim().isNotEmpty ||
          qolipCodes.any((code) => code.trim().isNotEmpty)) {
        throw _invalidQolipAutomaticConfirmation();
      }
    }
    if (!isCanonicalApparatusId(normalizedApparatusId)) {
      throw const MobileApiException(
        code: 'apparatus_id_invalid',
        message: 'Canonical apparatus ID noto‘g‘ri',
      );
    }
    final trimmedIssueNote = issueNote.trim();
    if (freezeWithIssue && trimmedIssueNote.isEmpty) {
      throw const MobileApiException(
        code: 'issue_note_required',
        message: 'Muammo izohini kiriting',
      );
    }
    if (freezeWithIssue && action != 'freeze') {
      throw const MobileApiException(
        code: 'freeze_with_issue_only_on_freeze',
        message: 'Muammo bilan yakunlash faqat muzlatish amalida mumkin',
      );
    }
    if (action == 'freeze' &&
        !freezeWithIssue &&
        freezeRequestId.trim().isEmpty) {
      throw const MobileApiException(
        code: 'freeze_action_requires_issue',
        message: 'Muzlatish amalida muammo izohi majburiy',
      );
    }
    final issueFreezeRequested = action == 'freeze' && freezeWithIssue;
    if (await TestModeController.instance.isEnabled()) {
      if (qolipConfirmation != null) {
        throw const MobileApiException(
          code: 'qolip_automatic_confirmation_unavailable',
          message:
              'Qoliplarni avtomatik tasdiqlash ERP ulanishini talab qiladi',
        );
      }
      if (action == 'start' || action == 'resume') {
        await _requireTestModeOrderQolipsAvailable(orderId);
      }
      if (outputPaddonCode.trim().isNotEmpty) {
        throw const MobileApiException(
            code: 'paddon_invalid_input',
            message: 'Paddonga avtomatik qo‘shish ERP ulanishini talab qiladi');
      }
      if (completeWithoutOutput) {
        throw const MobileApiException(
            code: 'queue_action_not_allowed',
            message: 'Rulonsiz yakunlash ERP ulanishini talab qiladi');
      }
      if (rezkaRecordFrameIndex != null) {
        throw const MobileApiException(
          code: 'rezka_individual_print_requires_backend',
          message: 'Bittalab saqlash ERP ulanishini talab qiladi',
        );
      }
      return _adminApparatusQueueActionResultTestMode(
        apparatus: apparatus,
        orderId: orderId,
        action: action,
        materialBarcode: materialBarcode,
        materialBarcodes: materialBarcodes,
        qolipCode: qolipCode,
        qolipCodes: qolipCodes,
        producedQty: producedQty,
        grossQty: grossQty,
        bobinaKg: bobinaKg,
        diameter: diameter,
        returnInkKg: returnInkKg,
        laminationPrintLeftoverRolls: laminationPrintLeftoverRolls,
        laminationFilmLeftoverRolls: laminationFilmLeftoverRolls,
        rezkaBosmaWaste: rezkaBosmaWaste,
        rezkaLaminationWaste: rezkaLaminationWaste,
        rezkaEdgeWaste: rezkaEdgeWaste,
        totalWaste: totalWaste,
        finishedGoodsKg: finishedGoodsKg,
        finishedGoodsMeter: finishedGoodsMeter,
        rezkaFrames: rezkaFrames,
        uom: uom,
        qrPayload: qrPayload,
        progressBatchId: progressBatchId,
        customerName: customerName,
        driverUrl: driverUrl,
        printTransport: printTransport,
        printer: printer,
        printMode: printMode,
        completionRequestNote: completionRequestNote,
        returnedPaintItems: returnedPaintItems,
        returnedPaintImageId: returnedPaintImageId,
        fullCompletionReportRequired: fullCompletionReportRequired,
        workerHandoff: workerHandoff,
        removeRollFromApparatus: removeRollFromApparatus,
        freezeRequestId: freezeRequestId,
        freezeWithIssue: freezeWithIssue,
        issueNote: issueNote,
        normalizedApparatusId: normalizedApparatusId,
        trimmedIssueNote: trimmedIssueNote,
        issueFreezeRequested: issueFreezeRequested,
      );
    }
    if (requestScope != null && requestScope != currentSessionReadScope()) {
      throw MobileApiException(
        code: action == 'resume' ? 'resume_pause_changed' : 'roll_cycle_conflict',
        message: '',
      );
    }
    return _adminApparatusQueueActionResultBackend(
      qolipConfirmation: qolipConfirmation,
      includeControl: includeControl,
      outputPaddonCode: outputPaddonCode,
      printPreflightHoldId: printPreflightHoldId,
      completeWithoutOutput: completeWithoutOutput,
      rezkaRecordFrameIndex: rezkaRecordFrameIndex,
      pauseId: pauseId,
      rollCycleId: rollCycleId,
      rezkaOutputCycle: rezkaOutputCycle,
      rezkaExpectedEpoch: rezkaExpectedEpoch,
      rezkaExpectedKadrCounts: rezkaExpectedKadrCounts,
      apparatus: apparatus,
      orderId: orderId,
      action: action,
      materialBarcode: materialBarcode,
      materialBarcodes: materialBarcodes,
      qolipCode: qolipCode,
      qolipCodes: qolipCodes,
      producedQty: producedQty,
      grossQty: grossQty,
      bobinaKg: bobinaKg,
      diameter: diameter,
      returnInkKg: returnInkKg,
      laminationPrintLeftoverRolls: laminationPrintLeftoverRolls,
      laminationFilmLeftoverRolls: laminationFilmLeftoverRolls,
      rezkaBosmaWaste: rezkaBosmaWaste,
      rezkaLaminationWaste: rezkaLaminationWaste,
      rezkaEdgeWaste: rezkaEdgeWaste,
      totalWaste: totalWaste,
      finishedGoodsKg: finishedGoodsKg,
      finishedGoodsMeter: finishedGoodsMeter,
      rezkaFrames: rezkaFrames,
      uom: uom,
      qrPayload: qrPayload,
      progressBatchId: progressBatchId,
      customerName: customerName,
      driverUrl: driverUrl,
      printTransport: printTransport,
      printer: printer,
      printMode: printMode,
      completionRequestNote: completionRequestNote,
      returnedPaintItems: returnedPaintItems,
      returnedPaintImageId: returnedPaintImageId,
      fullCompletionReportRequired: fullCompletionReportRequired,
      workerHandoff: workerHandoff,
      removeRollFromApparatus: removeRollFromApparatus,
      freezeRequestId: freezeRequestId,
      freezeWithIssue: freezeWithIssue,
      issueNote: issueNote,
      trimmedIssueNote: trimmedIssueNote,
    );
  }
}
