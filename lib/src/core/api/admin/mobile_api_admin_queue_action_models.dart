part of '../mobile_api.dart';

class AdminRecordedRezkaFrame {
  const AdminRecordedRezkaFrame({
    required this.index,
    required this.batchId,
    required this.qrPayload,
    required this.input,
    this.recordedSequence,
  });

  final int index;
  final String batchId;
  final String qrPayload;
  final Map<String, dynamic> input;
  final int? recordedSequence;

  String get issueNote => (input['issue_note'] as String? ?? '').trim();
  bool get isIssue => issueNote.isNotEmpty;
  String get peremotkaReason => (input['peremotka_reason'] as String? ?? '').trim();
  bool get isPeremotka => peremotkaReason.isNotEmpty;
}

class AdminRezkaOutputReport {
  const AdminRezkaOutputReport({
    required this.cycleId,
    this.frames = const [],
    this.layoutOutputs = const [],
    this.referenceFrameIndex,
    this.includeBobinaInNet,
    this.atomicSaveEpoch = '',
    this.peremotkaSupported = false,
  });

  final String cycleId;
  final List<AdminRecordedRezkaFrame> frames;
  final List<Map<String, dynamic>> layoutOutputs;
  final bool? includeBobinaInNet;
  final String atomicSaveEpoch;
  final bool peremotkaSupported;

  /// One-based first saved healthy output, stable across reopening the dialog.
  final int? referenceFrameIndex;

  AdminRecordedRezkaFrame? frameAt(int zeroBasedIndex) {
    for (final frame in frames) {
      if (frame.index == zeroBasedIndex + 1) return frame;
    }
    return null;
  }

  static AdminRezkaOutputReport? fromSession(Map session) {
    final payload = session['payload_json'];
    if (payload is! Map) return null;
    return tryFromJson({
      'cycle_id': payload['rezka_output_cycle'] ?? session['session_id'],
      'frames': payload['rezka_output_report'] ?? const [],
      'layout_outputs': payload['rezka_layout_outputs'],
      'reference_frame_index': payload['rezka_reference_frame_index'],
    });
  }

  static AdminRezkaOutputReport? tryFromJson(
    dynamic raw, {
    String atomicSaveEpoch = '',
    bool peremotkaSupported = false,
  }) {
    if (raw is! Map || raw['cycle_id'] is! String || raw['frames'] is! List) {
      return null;
    }
    final cycle = (raw['cycle_id'] as String).trim();
    if (cycle.isEmpty) return null;
    final frames = <AdminRecordedRezkaFrame>[];
    final indices = <int>{};
    final batches = <String>{};
    for (final slot in raw['frames'] as List) {
      if (slot is! Map ||
          slot['frame_index'] is! int ||
          slot['input'] is! Map) {
        return null;
      }
      final index = slot['frame_index'] as int;
      final batchId = slot['batch_id']?.toString() ?? '';
      final qr = slot['qr_payload']?.toString() ?? '';
      final recordedSequence = slot['recorded_sequence'];
      final input = slot['input'] as Map;
      final note = input['issue_note'];
      final peremotka = input['peremotka_reason'];
      if ((note != null && note is! String) ||
          (peremotka != null && peremotka is! String)) {
        return null;
      }
      final isIssue = note is String && note.trim().isNotEmpty;
      if ((isIssue && peremotka is String && peremotka.trim().isNotEmpty) ||
          index <= 0 ||
          !indices.add(index) ||
          (isIssue
              ? batchId.isNotEmpty || qr.isNotEmpty
              : batchId.isEmpty || qr.isEmpty || !batches.add(batchId))) {
        return null;
      }
      frames.add(AdminRecordedRezkaFrame(
        index: index,
        batchId: batchId,
        qrPayload: qr,
        recordedSequence: recordedSequence is int && recordedSequence > 0
            ? recordedSequence
            : null,
        input: Map<String, dynamic>.unmodifiable(
            (slot['input'] as Map).cast<String, dynamic>()),
      ));
    }
    final reference = raw['reference_frame_index'];
    if (reference != null &&
        (reference is! int ||
            !frames.any((frame) =>
                frame.index == reference && !frame.isIssue && !frame.isPeremotka))) {
      return null;
    }
    return AdminRezkaOutputReport(
        referenceFrameIndex: reference as int?,
        includeBobinaInNet: raw['include_bobina_in_net'] is bool
            ? raw['include_bobina_in_net'] as bool
            : null,
        atomicSaveEpoch: atomicSaveEpoch,
        peremotkaSupported: peremotkaSupported || raw['peremotka_supported'] == true,
        cycleId: cycle, frames: List.unmodifiable(frames),
        layoutOutputs: (raw['layout_outputs'] is List ? raw['layout_outputs'] as List : const [])
            .map((item) => item is Map
                ? Map<String, dynamic>.unmodifiable(item.cast<String, dynamic>())
                : const <String, dynamic>{})
            .toList(growable: false));
  }
}

class AdminApparatusQueueActionResult {
  const AdminApparatusQueueActionResult({
    required this.states,
    this.revision,
    this.epoch = '',
    this.controlState,
    this.workActivity,
    this.hasWorkActivity = false,
    this.orderStatus = const AdminProductionOrderStatusDetail(),
    this.hasOrderStatus = true,
    this.orderControl,
    this.progressBatch,
    this.progressBatches = const [],
    this.rezkaOutputReport,
    this.rezkaFrameAlreadySaved = false,
    this.completionRequest,
    this.printJob,
    this.printJobs = const [],
  });

  final Map<String, String> states;
  final int? revision;
  final String epoch;
  final AdminPrintPreflightControlState? controlState;

  bool get hasSnapshotCursor =>
      revision != null && revision! >= 0 && epoch.isNotEmpty;
  final AdminQueueWorkActivity? workActivity;
  final bool hasWorkActivity;
  final AdminProductionOrderStatusDetail orderStatus;
  final bool hasOrderStatus;
  final AdminOrderControlState? orderControl;
  final AdminProgressBatch? progressBatch;
  final List<AdminProgressBatch> progressBatches;
  final AdminRezkaOutputReport? rezkaOutputReport;
  final bool rezkaFrameAlreadySaved;
  final AdminCompletionRequestNotification? completionRequest;
  final UsbRpsPrintRequest? printJob;
  final List<UsbRpsPrintRequest> printJobs;
}
