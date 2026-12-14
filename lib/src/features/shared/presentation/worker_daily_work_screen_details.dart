part of 'worker_daily_work_screen.dart';

class _DailyWorkCorrectionReasonDialogState
    extends State<_DailyWorkCorrectionReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(_reason.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.comment_rounded),
      title: Text(
        context.l10n.productionText('worker.daily.correction.title'),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('daily-work-wip-correction-reason'),
              controller: _reason,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: context.l10n.noteTitle,
                hintText: context.l10n.productionText(
                  'worker.daily.correction.hint',
                ),
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
              validator: (value) => value?.trim().isEmpty ?? true
                  ? context.l10n.productionText(
                      'worker.daily.correction.required',
                    )
                  : null,
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('daily-work-wip-correction-confirm'),
              onPressed: _save,
              child: Text(context.l10n.save),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.productionText('worker.action.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyWorkStatusChip extends StatelessWidget {
  const _DailyWorkStatusChip({required this.batch});

  final AdminProgressBatch batch;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = dailyWorkStatus(batch);
    final (background, foreground) = switch (status) {
      'Ishlatilgan' => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      'Jarayonda' => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      _ => (scheme.primaryContainer, scheme.onPrimaryContainer),
    };
    return AppStatusChip(
      label: _dailyWorkStatusLabel(context, batch),
      background: background,
      foreground: foreground,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      textStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
    );
  }
}

class _DailyWorkEmpty extends StatelessWidget {
  const _DailyWorkEmpty({this.messageKey = 'worker.daily.empty'});

  final String messageKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Text(
          context.l10n.productionText(messageKey),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

String _dailyWorkStatusLabel(
  BuildContext context,
  AdminProgressBatch batch,
) {
  return switch (dailyWorkStatus(batch)) {
    'Ishlatilgan' => context.l10n.productionText('worker.daily.used'),
    'Jarayonda' => context.l10n.productionText(
        'worker.queue.status.in_progress',
      ),
    _ => context.l10n.productionText('worker.wip.waiting'),
  };
}

bool _canCorrectWip(AdminProgressBatch batch) {
  final profile = AppSession.instance.profile;
  return batch.wipStatus.trim().toLowerCase() == 'waiting' &&
      (profile?.role != UserRole.rezkaMaster ||
          batch.workerRef.trim() == profile!.ref.trim());
}

String _dailyWorkFirstNotEmpty(Iterable<String> values) {
  for (final value in values) {
    if (value.trim().isNotEmpty) {
      return value.trim();
    }
  }
  return '—';
}

String _dailyWorkApparatusLabel(
  Iterable<String> assignedApparatus,
  Iterable<AdminApparatus> catalog,
  AppLocalizations l10n,
) {
  final assignedIds = assignedApparatus.map((id) => id.trim()).toSet();
  final assigned = catalog
      .where((apparatus) => assignedIds.contains(apparatus.id.trim()))
      .toList(growable: false);
  if (assigned.any((apparatus) => apparatus.operation == 'print')) {
    return l10n.productionText('worker.daily.apparatus.print');
  }
  if (assigned.any((apparatus) => apparatus.operation == 'cut')) {
    return l10n.productionText('worker.daily.apparatus.cutting');
  }
  if (assigned.any((apparatus) => apparatus.operation == 'laminate')) {
    return l10n.productionText('worker.daily.apparatus.lamination');
  }
  for (final apparatus in assigned) {
    if (apparatus.name.trim().isNotEmpty) return apparatus.name.trim();
  }
  return l10n.productionText('worker.daily.apparatus.worker');
}

String _dailyWorkDateLabel(DateTime value) {
  return '${value.day.toString().padLeft(2, '0')}.'
      '${value.month.toString().padLeft(2, '0')}.${value.year}';
}

String _dailyWorkIdSuffix(String value) {
  final trimmed = value.trim().toLowerCase();
  if (trimmed.isEmpty) return '';
  final parts = trimmed.split(RegExp(r'[:/_-]+'));
  for (var i = parts.length - 1; i >= 0; i--) {
    if (parts[i].isNotEmpty) return parts[i];
  }
  return '';
}

/// Worker-facing WIP code: real QR/EPC payload first, never a raw
/// 80-char internal id. Falls back to a short tail of batchId.
String _dailyWorkDisplayCode(AdminProgressBatch batch) {
  final qr = batch.qrPayload.trim();
  if (qr.isNotEmpty) return qr;
  final id = batch.batchId.trim();
  if (id.isEmpty) return '—';
  if (id.length <= 24) return id;
  return '…${id.substring(id.length - 12)}';
}

String _dailyWorkQrOrDash(AdminProgressBatch batch) {
  final qr = batch.qrPayload.trim();
  if (qr.isNotEmpty) return qr;
  return _dailyWorkDisplayCode(batch);
}

/// Length in meters: finished-goods meter first, then produced qty when uom is m.
double? _dailyWorkLengthM(AdminProgressBatch batch) {
  if (batch.finishedGoodsMeter != null &&
      batch.finishedGoodsMeter!.isFinite &&
      batch.finishedGoodsMeter! > 0) {
    return batch.finishedGoodsMeter;
  }
  if (batch.uom.trim().toLowerCase() == 'm' &&
      batch.producedQty.isFinite &&
      batch.producedQty > 0) {
    return batch.producedQty;
  }
  return null;
}

/// Backend `label_item_name` has legacy form
/// `"<Mahsulot> yarim tayyor mahsulot, apparat: <raw-id>, <holat>"`.
/// Workers must never see the raw `apparatus:...` id — keep only product part.
String _dailyWorkProductTitle(AdminProgressBatch batch, [int index = 0]) {
  final candidates = <String>[
    batch.labelItemName.trim(),
    batch.labelItemCode.trim(),
  ];
  for (final raw in candidates) {
    if (raw.isEmpty) continue;
    var title = raw;
    final apparatIdx = title.toLowerCase().indexOf(', apparat:');
    if (apparatIdx > 0) {
      title = title.substring(0, apparatIdx).trim();
    } else {
      final bareIdx = title.toLowerCase().indexOf('apparat:');
      if (bareIdx > 0 && title.substring(0, bareIdx).trim().isNotEmpty) {
        title = title.substring(0, bareIdx).trim().replaceAll(
              RegExp(r'[,;:-]\s*$'),
              '',
            );
      }
    }
    if (title.isNotEmpty) return title;
  }
  return index > 0 ? 'WIP $index' : 'WIP';
}

String _dailyWorkReprintError(Object error, AppLocalizations l10n) {
  if (error is MobileApiException) {
    return l10n.productionErrorMessage(
      error.code,
      fallback: l10n.productionText('worker.daily.reprint_failed'),
    );
  }
  return l10n.productionText('worker.daily.reprint_failed');
}

String _dailyWorkCorrectionError(Object error, AppLocalizations l10n) {
  if (error is MobileApiException) {
    return l10n.productionErrorMessage(
      error.code,
      fallback: l10n.productionText('worker.daily.correction_failed'),
    );
  }
  return l10n.productionText('worker.daily.correction_failed');
}
