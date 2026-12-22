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

  ValueChanged<String>? _metreEditor(_MicronRun cut) {
    if (_submittingCutId != null ||
        _submittedCutIds.contains(_cutSubmission(cut)['request_id'])) {
      return null;
    }
    return (id) => _editCutMetres(cut, id);
  }

  Future<void> _editCutMetres(_MicronRun cut, String id) async {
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
    final initial = run.output(id);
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
              ? run.editOrderMetres(order, value, widths)
              : null;
          final error = !valid
              ? 'Bichim yangilandi. Metrajni qayta tekshiring.'
              : value == null || value <= 0
                  ? 'Musbat metraj kiriting.'
                  : value > order.metres
                      ? 'Ko‘pi bilan ${_cutNumber(order.metres)} m kiritish mumkin.'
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
                    '${cut.micron} µm · $lanes kadr × ${_cutNumber(order.width)} mm',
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
                  labelText: 'Bichimga olinadigan jami metraj',
                  suffixText: 'm',
                  border: const OutlineInputBorder(),
                  errorText: error,
                  errorMaxLines: 2,
                ),
                onChanged: (text) => update(() => input = text),
              ),
              const SizedBox(height: 10),
              if (preview != null && value != null) ...[
                if (lanes > 1) metric('Har bir kadrga', value / lanes),
                metric('Bichilmay qoladi', order.metres - value),
                metric('Keng rulon', preview.metres),
                metric(
                    'Jami astatka',
                    preview.variants
                        .where((v) => v.orderId != null)
                        .fold<double>(0, (sum, v) => sum + v.total)),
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
        input.trim().replaceAll(',', '.') == initialText) {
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
