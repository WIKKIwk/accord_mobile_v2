import '../../../../core/api/mobile_api.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/localization/app_localizations.dart';

part 'report_status.dart';

String humanReason(String value, [AppLocalizations? l10n]) {
  final reason = value.trim();
  if (reason.isEmpty) {
    return '';
  }
  return switch (reason) {
    'apparatus_issue' => _qrText(
        l10n,
        'worker.qr.reason.apparatus_issue',
        'Aparatdagi nosozlik',
      ),
    'worker_issue' => _qrText(
        l10n,
        'worker.qr.reason.worker_issue',
        'Xodim bilan bog‘liq sabab',
      ),
    'material_issue' => _qrText(
        l10n,
        'worker.qr.reason.material_issue',
        'Homashyo bilan bog‘liq sabab',
      ),
    'quality_issue' => _qrText(
        l10n,
        'worker.qr.reason.quality_issue',
        'Sifat bilan bog‘liq sabab',
      ),
    'other' => _qrText(l10n, 'worker.qr.reason.other', 'Boshqa sabab'),
    _ => reason.contains('_')
        ? '${reason.replaceAll('_', ' ')[0].toUpperCase()}${reason.replaceAll('_', ' ').substring(1)}'
        : reason,
  };
}

String progressQrTimelineTitle(
  String action, {
  AppLocalizations? l10n,
}) {
  final normalized = action.trim();
  final translation = switch (normalized) {
    'start' => ('worker.qr.timeline.start', 'Bosqichdagi ish boshlandi'),
    'pause' => (
        'worker.qr.timeline.pause',
        'Bosqichdagi ish vaqtincha to‘xtatildi',
      ),
    'detach_roll' => (
        'worker.qr.timeline.detach_roll',
        'Bosqichdagi rulon yechildi'
      ),
    'resume' => (
        'worker.qr.timeline.resume',
        'Bosqichdagi ish davom ettirildi'
      ),
    'roll_complete' => (
        'worker.qr.timeline.roll_complete',
        'Bitta rulon yakunlandi'
      ),
    'complete' => ('worker.qr.timeline.complete', 'Bosqichdagi ish yakunlandi'),
    _ => null,
  };
  if (translation == null) {
    return stateLabel(action, l10n: l10n);
  }
  return l10n?.productionText(translation.$1) ?? translation.$2;
}

String logSentence(AdminProductionOrderLogEntry log, String time,
    AppLocalizations? l10n, Map<String, String> apparatusNamesById) {
  final actor = log.actorDisplayName.trim().isNotEmpty
      ? log.actorDisplayName.trim()
      : _qrText(l10n, 'worker.qr.report.editor', 'Ijrochi');
  final apparatus = canonicalApparatusLabel(
    log.apparatus,
    apparatusNamesById,
  );
  final actionKey = switch (log.action.trim()) {
    'start' => 'worker.qr.timeline.action.start',
    'pause' => 'worker.qr.timeline.action.pause',
    'detach_roll' => 'worker.qr.timeline.action.detach_roll',
    'resume' => 'worker.qr.timeline.action.resume',
    'roll_complete' => 'worker.qr.timeline.action.roll_complete',
    'complete' => 'worker.qr.timeline.action.complete',
    _ => 'worker.qr.timeline.action.generic',
  };
  final actionSentence = _qrText(
    l10n,
    actionKey,
    _logSentenceFallback(log.action, actor, apparatus),
    values: {'actor': actor, 'apparatus': apparatus},
  );
  return [
    actionSentence,
    if (time.trim().isNotEmpty)
      _qrText(
        l10n,
        'worker.qr.timeline.time',
        'Vaqt: $time.',
        values: {'time': time},
      ),
  ].join(' ');
}

String currentQueueState(
  Map<String, Map<String, String>> queueStates,
  String orderId,
  String apparatus,
) {
  final normalizedOrderId = orderId.trim();
  if (normalizedOrderId.isEmpty) {
    return '';
  }
  final normalizedApparatus = apparatus.trim();
  if (normalizedApparatus.isNotEmpty) {
    return queueStates[normalizedApparatus]?[normalizedOrderId]?.trim() ?? '';
  }
  return '';
}

String quantityTextFromParts(double qty, String uom) {
  return formatQuantityWithUnit(
    qty,
    uom,
    trimTrailingZeros: true,
  );
}

String displayNumber(num value) {
  final asDouble = value.toDouble();
  if (asDouble == asDouble.roundToDouble()) {
    return asDouble.toInt().toString();
  }
  return asDouble.toString();
}

String rawMaterialStatusLabel(String value, [AppLocalizations? l10n]) {
  final key = switch (value.trim()) {
    'available' => 'worker.qr.material.status_available',
    'return_pending' => 'worker.returns.pending',
    'in_use' => 'worker.qr.material.status_in_use',
    'consumed' => 'worker.qr.material.status_consumed',
    'reserved' => 'worker.qr.material.status_reserved',
    _ => null,
  };
  if (key == null) {
    return value;
  }
  return _qrText(l10n, key, _rawMaterialStatusLabelFallback(value));
}

String rawMaterialStatusSentence(String value, [AppLocalizations? l10n]) {
  final key = switch (value.trim()) {
    'available' => 'worker.qr.material.status_available',
    'return_pending' => 'worker.returns.pending',
    'in_use' => 'worker.qr.material.status_in_use',
    'consumed' => 'worker.qr.material.status_consumed',
    'reserved' => 'worker.qr.material.status_reserved',
    _ => null,
  };
  if (value.trim().isEmpty) {
    return '';
  }
  if (key != null) {
    return _qrText(
      l10n,
      key,
      _rawMaterialStatusSentenceFallback(value),
    );
  }
  return _qrText(
    l10n,
    'worker.qr.material.status_generic',
    'Homashyo holati: ${rawMaterialStatusLabel(value).toLowerCase()}.',
    values: {
      'status': rawMaterialStatusLabel(value, l10n).toLowerCase(),
    },
  );
}

String rawMaterialName(AdminRawMaterialLookup report) {
  if (report.itemName.trim().isNotEmpty) {
    return report.itemName.trim();
  }
  if (report.itemCode.trim().isNotEmpty) {
    return report.itemCode.trim();
  }
  return 'Homashyo';
}

String rawMaterialSummary(
  AdminRawMaterialLookup report,
  String queueState,
  AppLocalizations? l10n,
  Map<String, String> apparatusNamesById,
) {
  final assignment = report.assignment;
  final order = report.order;
  final materialName = rawMaterialName(report);
  final quantity = quantityTextFromParts(report.qty, report.uom);
  if (assignment == null) {
    return [
      _qrText(
        l10n,
        'worker.qr.material.scanned',
        '$materialName homashyosi scan qilindi.',
        values: {'name': materialName},
      ),
      if (quantity.trim().isNotEmpty)
        _qrText(
          l10n,
          'worker.qr.material.quantity',
          'Miqdori: $quantity.',
          values: {'quantity': quantity},
        ),
      rawMaterialStatusSentence(report.status, l10n),
      _qrText(
        l10n,
        'worker.qr.material.unassigned',
        'Bu homashyo hali hech qaysi orderga ulanmagan.',
      ),
    ].where((item) => item.trim().isNotEmpty).join(' ');
  }
  final orderTitle = order?.title.trim().isNotEmpty == true
      ? order!.title.trim()
      : assignment.orderId.trim();
  final orderNumber = order?.orderNumber.trim() ?? '';
  return [
    _qrText(
      l10n,
      'worker.qr.material.scanned',
      '$materialName homashyosi scan qilindi.',
      values: {'name': materialName},
    ),
    if (quantity.trim().isNotEmpty)
      _qrText(
        l10n,
        'worker.qr.material.quantity',
        'Miqdori: $quantity.',
        values: {'quantity': quantity},
      ),
    if (orderNumber.isNotEmpty)
      _qrText(
        l10n,
        'worker.qr.material.assigned_order_number',
        'Bu homashyo Zakaz $orderNumber bo‘yicha $orderTitle orderiga ulangan.',
        values: {'number': orderNumber, 'order': orderTitle},
      ),
    if (orderNumber.isEmpty)
      _qrText(
        l10n,
        'worker.qr.material.assigned_order',
        'Bu homashyo $orderTitle orderiga ulangan.',
        values: {'order': orderTitle},
      ),
    _qrText(
      l10n,
      'worker.qr.material.assigned_apparatus',
      'Homashyo ${canonicalApparatusLabel(assignment.apparatus, apparatusNamesById)} aparatida ishlatiladi.',
      values: {
        'apparatus': canonicalApparatusLabel(
          assignment.apparatus,
          apparatusNamesById,
        ),
      },
    ),
    apparatusPurposeSentence(assignment.apparatus, l10n),
    if (queueState.trim().isNotEmpty)
      _qrText(
        l10n,
        'worker.qr.material.queue_state',
        'Orderning shu aparatdagi holati: ${stateDescription(queueState)}.',
        values: {'state': stateDescription(queueState, l10n: l10n)},
      ),
    if (assignment.assignedByName.trim().isNotEmpty)
      _qrText(
        l10n,
        'worker.qr.material.assigned_by',
        '${assignment.assignedByName.trim()} tomonidan ulangan.',
        values: {'name': assignment.assignedByName.trim()},
      ),
  ].join(' ');
}

String canonicalApparatusLabel(
  String apparatusId,
  Map<String, String> apparatusNamesById,
) {
  final normalized = apparatusId.trim();
  if (normalized.isEmpty) {
    return '';
  }
  final displayName = apparatusNamesById[normalized]?.trim() ?? '';
  return displayName.isEmpty ? normalized : displayName;
}

String _qrText(
  AppLocalizations? l10n,
  String key,
  String fallback, {
  Map<String, Object?> values = const {},
}) {
  return l10n?.productionText(key, values: values) ?? fallback;
}

String _lowercaseFirst(String value) {
  if (value.isEmpty) {
    return value;
  }
  return '${value[0].toLowerCase()}${value.substring(1)}';
}

String _logSentenceFallback(String action, String actor, String apparatus) {
  return switch (action.trim()) {
    'start' => '$actor $apparatus bosqichida ishni boshladi.',
    'pause' => '$actor $apparatus bosqichidagi ishni vaqtincha to‘xtatdi.',
    'detach_roll' => '$actor $apparatus bosqichidagi rulonni yechdi.',
    'resume' => '$actor $apparatus bosqichidagi ishni davom ettirdi.',
    'roll_complete' =>
      '$actor $apparatus bosqichidagi bitta rulonni yakunladi.',
    'complete' => '$actor $apparatus bosqichidagi ishni yakunladi.',
    _ => '$actor $apparatus bosqichida amal bajardi.',
  };
}

String _rawMaterialStatusLabelFallback(String value) {
  return switch (value.trim()) {
    'available' => 'Omborda mavjud',
    'return_pending' => 'Qaytarish kutilmoqda',
    'in_use' => 'Ishlatilmoqda',
    'consumed' => 'Ishlatib bo‘lingan',
    'reserved' => 'Band qilingan',
    _ => value,
  };
}

String _rawMaterialStatusSentenceFallback(String value) {
  return switch (value.trim()) {
    'available' => 'Bu homashyo omborda mavjud.',
    'in_use' => 'Bu homashyo ishlab chiqarishda ishlatilmoqda.',
    'consumed' => 'Bu homashyo ishlatib bo‘lingan.',
    'reserved' => 'Bu homashyo order uchun band qilingan.',
    _ =>
      'Homashyo holati: ${_rawMaterialStatusLabelFallback(value).toLowerCase()}.',
  };
}
