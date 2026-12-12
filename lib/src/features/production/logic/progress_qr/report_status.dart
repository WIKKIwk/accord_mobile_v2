part of 'report_text.dart';

String stateLabel(String value, {AppLocalizations? l10n}) {
  final normalized = value.trim();
  final translation = switch (normalized) {
    'start' => ('worker.qr.status.started', 'Boshlandi'),
    'pause' => ('worker.action.pause', 'Pauza'),
    'detach_roll' => ('worker.qr.status.roll_removed', 'Rulon yechildi'),
    'resume' => ('worker.qr.status.resumed', 'Davom etdi'),
    'complete' => ('worker.qr.status.finished', 'Tugadi'),
    'pending' => ('worker.qr.status.waiting_start', 'Kutilmoqda'),
    'in_progress' || 'active' => ('worker.qr.status.in_progress', 'Jarayonda'),
    'paused' => ('worker.qr.status.paused', 'Pauzada'),
    'roll_detached' => ('worker.qr.status.roll_removed', 'Rulon yechilgan'),
    'completed' => ('worker.qr.status.completed', 'Tugagan'),
    'waiting' => ('worker.qr.status.waiting_work', 'Keyingi ishni kutmoqda'),
    'in_use' => ('worker.qr.status.in_progress', 'Ish jarayonida'),
    'processed' || 'consumed_by_next_stage' => (
        'worker.qr.status.used',
        'Keyingi bosqichda ishlatilgan'
      ),
    'free_wip' || 'finished_pending_acceptance' => (
        'worker.qr.status.waiting_stock',
        'Omborga topshirishni kutmoqda'
      ),
    'accepted_to_stock' => (
        'worker.qr.status.accepted_stock',
        'Omborga qabul qilingan'
      ),
    'waiting_next_stage' => (
        'worker.qr.status.waiting_next',
        'Keyingi bosqichni kutmoqda'
      ),
    _ => null,
  };
  if (translation == null) {
    return value;
  }
  return l10n?.productionText(translation.$1) ?? translation.$2;
}

String stateDescription(String value, {AppLocalizations? l10n}) {
  final normalized = value.trim();
  final translation = switch (normalized) {
    'start' => ('worker.qr.state.started', 'ish boshlangan'),
    'pause' => ('worker.qr.state.paused', 'ish pauzaga olingan'),
    'detach_roll' || 'roll_detached' => (
        'worker.qr.state.roll_removed',
        'rulon yechilgan'
      ),
    'resume' => ('worker.qr.state.resumed', 'ish davom ettirilgan'),
    'complete' || 'completed' => ('worker.qr.state.completed', 'ish tugagan'),
    'pending' || 'waiting' => (
        'worker.qr.state.waiting_start',
        'ish boshlanishini kutyapti'
      ),
    'in_progress' || 'in_use' || 'active' => (
        'worker.qr.state.in_progress',
        'ish jarayonda'
      ),
    'paused' => ('worker.qr.state.paused', 'ish vaqtincha pauzada'),
    'stopped' || 'cancelled' => ('worker.qr.state.stopped', 'ish to‘xtatilgan'),
    'processed' || 'consumed_by_next_stage' => (
        'worker.qr.state.used_next',
        'keyingi bosqichda ishlatilgan'
      ),
    'free_wip' || 'finished_pending_acceptance' => (
        'worker.qr.state.waiting_stock',
        'omborga topshirishni kutmoqda'
      ),
    'accepted_to_stock' => (
        'worker.qr.status.accepted_stock',
        'omborga qabul qilingan'
      ),
    'waiting_next_stage' => (
        'worker.qr.state.waiting_next',
        'keyingi bosqichni kutmoqda'
      ),
    _ => null,
  };
  if (translation == null) {
    return stateLabel(value, l10n: l10n).toLowerCase();
  }
  return l10n?.productionText(translation.$1) ?? translation.$2;
}

String progressQrBatchDisplayState({
  required String batchStatus,
  required String queueState,
}) {
  final normalizedBatchStatus = batchStatus.trim();
  if (normalizedBatchStatus.isNotEmpty) {
    return normalizedBatchStatus;
  }
  return queueState;
}

String progressQrHumanStatusLabel({
  required String workStatus,
  required String flowStatus,
  required String wipStatus,
  AppLocalizations? l10n,
}) {
  final work = workStatus.trim();
  final flow = flowStatus.trim();
  final product = wipStatus.trim();
  if (flow == 'free_wip' || flow == 'finished_pending_acceptance') {
    return work == 'completed'
        ? _qrText(
            l10n,
            'worker.qr.status.completed_pending_stock',
            'Ushbu rulon omborga qabulni kutmoqda',
          )
        : _qrText(
            l10n,
            'worker.qr.status.waiting_stock',
            'Omborga topshirishni kutmoqda',
          );
  }
  if (flow == 'accepted_to_stock') {
    return _qrText(
      l10n,
      'worker.qr.status.accepted_stock',
      'Omborga qabul qilingan',
    );
  }
  if (flow == 'waiting_next_stage') {
    return _qrText(
      l10n,
      'worker.qr.status.waiting_next',
      'Keyingi bosqichni kutmoqda',
    );
  }
  if (flow == 'consumed_by_next_stage') {
    return _qrText(
      l10n,
      'worker.qr.status.consumed_next',
      'Keyingi bosqichda ishlatilgan',
    );
  }
  if (flow == 'in_progress') {
    return _qrText(l10n, 'worker.qr.status.in_progress', 'Ish jarayonida');
  }
  if (work.isNotEmpty) {
    return switch (work) {
      'completed' ||
      'complete' =>
        _qrText(l10n, 'worker.qr.status.completed', 'Ishi tugagan'),
      'paused' ||
      'pause' =>
        _qrText(l10n, 'worker.qr.status.paused', 'Ishi vaqtincha to‘xtatilgan'),
      'roll_detached' ||
      'detach_roll' =>
        _qrText(l10n, 'worker.qr.status.roll_removed', 'Ruloni yechilgan'),
      'in_progress' ||
      'start' ||
      'resume' =>
        _qrText(l10n, 'worker.qr.status.in_progress', 'Ish jarayonida'),
      'pending' || 'waiting' => _qrText(
          l10n, 'worker.qr.status.waiting_start', 'Ish boshlanishini kutmoqda'),
      _ => stateLabel(work, l10n: l10n),
    };
  }
  return switch (product) {
    'waiting' => _qrText(
        l10n,
        'worker.qr.status.waiting_work',
        'Keyingi ishni kutmoqda',
      ),
    'in_use' => _qrText(l10n, 'worker.qr.status.in_progress', 'Ish jarayonida'),
    'processed' => _qrText(
        l10n,
        'worker.qr.status.used',
        'Keyingi bosqichda ishlatilgan',
      ),
    _ => stateLabel(product, l10n: l10n),
  };
}

String progressQrTechnicalProductStatusLabel({
  required String workStatus,
  required String flowStatus,
  required String wipStatus,
  AppLocalizations? l10n,
}) {
  final flow = flowStatus.trim();
  final status = switch (flow) {
    'free_wip' || 'finished_pending_acceptance' => _lowercaseFirst(
        _qrText(l10n, 'worker.qr.status.free_wip', 'erkin WIP holatida'),
      ),
    'accepted_to_stock' => _lowercaseFirst(
        _qrText(
          l10n,
          'worker.qr.status.accepted_stock',
          'omborga qabul qilingan',
        ),
      ),
    'waiting_next_stage' => _lowercaseFirst(
        _qrText(
          l10n,
          'worker.qr.status.waiting_next',
          'keyingi bosqichni kutmoqda',
        ),
      ),
    'consumed_by_next_stage' => _lowercaseFirst(
        _qrText(
          l10n,
          'worker.qr.status.consumed_next',
          'keyingi bosqichda ishlatilgan',
        ),
      ),
    _ => progressQrHumanStatusLabel(
        workStatus: workStatus,
        flowStatus: flowStatus,
        wipStatus: wipStatus,
        l10n: l10n,
      ),
  };
  if (status.trim().isEmpty) {
    return '';
  }
  final productKind = switch (flow) {
    'free_wip' ||
    'finished_pending_acceptance' ||
    'accepted_to_stock' =>
      _qrText(l10n, 'worker.qr.status.product_ready', 'Tayyor mahsulot'),
    _ => _qrText(
        l10n,
        'worker.qr.status.semi_finished',
        'Yarim tayyor mahsulot',
      ),
  };
  return _qrText(
    l10n,
    'worker.qr.status.label',
    '$productKind holati: $status',
    values: {'kind': productKind, 'status': status},
  );
}

String apparatusPurposeSentence(String apparatus, [AppLocalizations? l10n]) {
  return _qrText(
    l10n,
    'worker.qr.apparatus.purpose.next',
    'U yerda keyingi ishlab chiqarish ishi bajariladi.',
  );
}
