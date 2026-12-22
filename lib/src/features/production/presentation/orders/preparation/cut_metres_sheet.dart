part of '../production_orders_screen.dart';

extension _CutMetresEditor on _PreparationOrdersListState {
  String _cutRowLabel(PreparationOrderListRow row, bool manual) {
    final left = <double>{
      for (final m in row.cuttingMicrons)
        if (_micron == null || _micron == m)
          if (row.metresFor(m) case final metres?
              when metres > 0 && metres < (row.cuttingLengthM ?? 0))
            metres,
      if (row.remainingMetres == null)
        for (final layer in row.materialLayers)
          if (layer.progress case final p?
              when p.remaining > 0 && p.ready + p.queued > 0)
            p.remaining,
    };
    return [
      if (left.isNotEmpty) 'Qoldiq ${left.map(_cutNumber).join(' / ')} m',
      if (manual && row.cuttingWidthMm != null)
        '${_cutNumber(row.cuttingWidthMm!)} mm',
    ].join(' · ');
  }

  bool _overVariantLimit(CuttingRun run) =>
      run.variantMetres > preparationVariantLimit(_cutSettings) + 1e-7;

  void Function(String, int)? _metreEditor(_MicronRun cut) {
    if (_submittingCutId != null ||
        _submittedCutIds.contains(_cutSubmission(cut)['request_id'])) {
      return null;
    }
    return (id, index) => _editCutMetres(cut, id, index);
  }

  Future<void> _editCutMetres(_MicronRun cut, String id, int index) async {
    final row = _rows.where((r) => r.id == id).firstOrNull;
    if (!_current || !_cutDataReady || row == null) return;
    final available = _dimensions(row, cut.micron);
    if (available == null) return;
    final order = (
      id: id,
      width: available.width,
      metres: min(available.metres, row.cuttingLengthM ?? available.metres),
    );
    final run = cut.run;
    final revision = _cutRevision;
    bool current() =>
        _current &&
        _cutDataReady &&
        revision == _cutRevision &&
        _submittingCutId == null &&
        (_activeCut ?? _manualCutDraft) == cut;
    final widths = {
      for (final group in _manualGroups(run))
        if (group.orderId case final key?) key: group.width
    };
    final lanes = run.lanes[id]!;
    final initial = run.laneMetres(id)[index];
    final wasLocked = run.locks[id]?.contains(index) == true;
    final canSpread =
        lanes > 1 + (run.locks[id]?.where((i) => i != index).length ?? 0);
    var redistribute = canSpread;
    var lock = wasLocked;
    final initialText =
        initial.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    var input = initialText;
    final result = await showModalBottomSheet<CuttingRun>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ValueListenableBuilder<int>(
        valueListenable: _listRevision,
        builder: (_, __, ___) => StatefulBuilder(builder: (ctx, update) {
          final valid = current();
          final raw = input.trim().replaceAll(',', '.');
          final value = raw == initialText
              ? initial
              : RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(raw)
                  ? double.tryParse(raw)
                  : null;
          final preview = valid && value != null
              ? run.editLane(order, index, value, widths,
                  redistribute: redistribute && value != initial, lock: lock)
              : null;
          final error = !valid
              ? 'Bichim yangilandi. Metrajni qayta tekshiring.'
              : value == null || value <= 0
                  ? 'Musbat metraj kiriting.'
                  : value > order.metres
                      ? 'Ko‘pi bilan ${_cutNumber(order.metres)} m kiritish mumkin.'
                      : preview == null
                          ? 'Kadrlar jami ${_cutNumber(order.metres)} m dan oshmasin. Har bir kadrga metraj qoldiring.'
                          : null;
          final theme = Theme.of(ctx);
          Widget metric(String label, double metres) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(label)),
                  Text('${_cutNumber(metres)} m',
                      style: theme.textTheme.titleSmall),
                ]),
              );
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: DetailSheet(children: [
              DetailSheetHeader(
                title: _cutOrderLabel(row),
                subtitle:
                    '${index + 1}-kadr / $lanes · ${cut.micron} µm · ${_cutNumber(order.width)} mm',
              ),
              if (row.cuttingLengthM case final length?)
                metric('Buyurtma metraji', length),
              metric('Bichish mumkin', order.metres),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('cut-order-metres'),
                autofocus: true,
                initialValue: initialText,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Kadr metraji',
                  suffixText: 'm',
                  border: const OutlineInputBorder(),
                  errorText: error,
                  errorMaxLines: 2,
                ),
                onChanged: (text) => update(() {
                  input = text;
                  lock = true;
                }),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kadrni qulflash'),
                value: lock,
                onChanged: (enabled) => update(() => lock = enabled),
              ),
              if (canSpread)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ochiq kadrlarni qayta taqsimlash'),
                  value: redistribute,
                  onChanged: (enabled) =>
                      update(() => redistribute = enabled == true),
                ),
              if (preview != null) ...[
                if (lanes > 1)
                  Wrap(spacing: 10, runSpacing: 4, children: [
                    for (final (i, m) in preview.laneMetres(id).indexed)
                      Text('${i + 1}-kadr · ${_cutNumber(m)} m',
                          style: theme.textTheme.labelMedium),
                  ]),
                const Divider(),
                metric('Buyurtmaga jami', preview.output(id)),
                metric('Bichilmay qoladi',
                    max(0.0, order.metres - preview.output(id))),
                metric('Keng rulon', preview.metres),
                metric('Jami astatka', preview.overrunMetres),
                if (_overVariantLimit(preview))
                  Text(
                      'Variant limiti ${_cutNumber(preparationVariantLimit(_cutSettings))} m. Topshirish uchun kadrlar metrajini moslang.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                    child: TextButton(
                  onPressed: () => Navigator.pop(sheet),
                  child: const Text('Bekor qilish'),
                )),
                Expanded(
                    child: FilledButton(
                  onPressed: preview == null
                      ? null
                      : () => Navigator.pop(sheet, preview),
                  child: const Text('Tasdiqlash'),
                )),
              ]),
            ]),
          );
        }),
      ),
    );
    if (result == null ||
        !current() ||
        (input.trim().replaceAll(',', '.') == initialText &&
            lock == wasLocked)) {
      return;
    }
    _updateCut(() {
      final edited = (micron: cut.micron, run: result);
      if (_activeCut != null) {
        _cutRuns = [..._shownCutRuns]..[_runIndex] = edited;
      }
      if (_cutMode == _CutMode.manual) _manualCutDraft = edited;
      _variantCutRuns = [];
      _variantCutApproved = false;
      _cutRevision++;
    });
    _listRevision.value++;
  }
}
