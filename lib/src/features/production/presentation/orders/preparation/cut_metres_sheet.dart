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
    final original = run.laneMetres(id);
    final locked = {...?run.locks[id]};
    var lengths = List.of(original);
    var selected = index;
    var fieldVersion = 0;
    String inputText(double value) =>
        value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    final result = await showModalBottomSheet<CuttingRun>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ValueListenableBuilder<int>(
        valueListenable: _listRevision,
        builder: (_, __, ___) => StatefulBuilder(builder: (ctx, update) {
          final valid = current();
          final value = lengths[selected];
          final preview = valid
              ? run.editLanes(order, lengths, widths, locked: locked)
              : null;
          final spread =
              valid && locked.length < lengths.length && lengths.length > 1
                  ? run.editLanes(order, lengths, widths,
                      locked: locked, distribute: true)
                  : null;
          final error = !valid
              ? 'Bichim yangilandi. Metrajni qayta tekshiring.'
              : !value.isFinite || value <= 0
                  ? 'Musbat metraj kiriting.'
                  : value > order.metres
                      ? 'Ko‘pi bilan ${_cutNumber(order.metres)} m kiritish mumkin.'
                      : preview == null
                          ? spread != null
                              ? 'Jami metraj oshdi. Kamaytiring yoki teng taqsimlang.'
                              : 'Kadrlar jami ${_cutNumber(order.metres)} m dan oshmasin.'
                          : null;
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          Widget metric(String label, double metres, {bool warning = false}) =>
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(label)),
                  Text('${_cutNumber(metres)} m',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: warning
                            ? (theme.brightness == Brightness.dark
                                ? Colors.amber.shade300
                                : Colors.amber.shade900)
                            : null,
                        fontWeight: FontWeight.bold,
                      )),
                ]),
              );

          Widget lane(int i, double width) {
            final active = i == selected;
            final fixed = locked.contains(i);
            final number = '${i + 1}-kadr';
            return SizedBox(
              width: width,
              child: Material(
                color: active ? colors.primaryContainer : colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: active ? colors.primary : colors.outlineVariant,
                    width: active ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  Semantics(
                    selected: active,
                    button: true,
                    child: InkWell(
                      key: ValueKey('cut-edit-lane-$i'),
                      onTap: !valid ||
                              active ||
                              value <= 0 ||
                              !value.isFinite ||
                              value > order.metres
                          ? null
                          : () => update(() {
                                selected = i;
                                fieldVersion++;
                              }),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 9, 4, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(number,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium?.copyWith(
                                    color: active
                                        ? colors.onPrimaryContainer
                                        : colors.onSurfaceVariant)),
                            const SizedBox(height: 3),
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  lengths[i].isFinite && lengths[i] > 0
                                      ? '${_cutNumber(lengths[i])} m'
                                      : '—',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: active
                                        ? colors.onPrimaryContainer
                                        : colors.onSurface,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: fixed
                        ? '$number qulfini ochish'
                        : '${number}ni qulflash',
                    iconSize: 19,
                    visualDensity: VisualDensity.compact,
                    color: fixed ? colors.primary : colors.onSurfaceVariant,
                    icon: Icon(
                        fixed ? Icons.lock_outline : Icons.lock_open_outlined),
                    onPressed: !valid
                        ? null
                        : () => update(() {
                              if (!locked.remove(i)) locked.add(i);
                            }),
                  ),
                ]),
              ),
            );
          }

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: DetailSheet(children: [
              DetailSheetHeader(
                title: _cutOrderLabel(row),
                subtitle: 'Mavjud metraj · ${_cutNumber(order.metres)} m',
              ),
              LayoutBuilder(builder: (_, box) {
                const gap = 6.0;
                final columns = min(lengths.length,
                    max(1, ((box.maxWidth + gap) / 80).floor()));
                final width = (box.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (var i = 0; i < lengths.length; i++) lane(i, width),
                ]);
              }),
              const SizedBox(height: 18),
              KeyedSubtree(
                key: ValueKey(fieldVersion),
                child: TextFormField(
                  key: const ValueKey('cut-order-metres'),
                  initialValue: inputText(value),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '${selected + 1}-kadr metraji',
                    suffixText: 'm',
                    border: const OutlineInputBorder(),
                    errorText: error,
                    errorMaxLines: 2,
                  ),
                  onChanged: (text) => update(() {
                    final raw = text.trim().replaceAll(',', '.');
                    lengths[selected] =
                        RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(raw)
                            ? double.tryParse(raw) ?? 0
                            : 0;
                    locked.add(selected);
                  }),
                ),
              ),
              if (lengths.length > 1) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.balance_outlined, size: 19),
                  label: const Text('Teng taqsimlash'),
                  onPressed: spread == null
                      ? null
                      : () => update(() {
                            lengths = spread.laneMetres(id);
                            fieldVersion++;
                          }),
                ),
              ],
              if (preview != null) ...[
                const Divider(height: 22),
                metric('Bichimga olinadi', preview.output(id)),
                metric('Buyurtmada qoladi',
                    max(0.0, order.metres - preview.output(id))),
                metric('Astatka', preview.overrunMetres,
                    warning: preview.overrunMetres > 0),
                if (_overVariantLimit(preview))
                  Text(
                      'Variant limiti ${_cutNumber(preparationVariantLimit(_cutSettings))} m. Topshirish uchun kadrlar metrajini moslang.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colors.error)),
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
        (listEquals(lengths, original) &&
            setEquals(locked, run.locks[id] ?? const <int>{}))) {
      return;
    }
    _applyCutEdit(cut, result);
  }

  void _applyCutEdit(_MicronRun cut, CuttingRun result) {
    _updateCut(() {
      if (_cutMode == _CutMode.manual) {
        _replan(manualRun: result);
        return;
      }
      final edited = (micron: cut.micron, run: result);
      if (_activeCut != null) {
        _cutRuns = [..._shownCutRuns]..[_runIndex] = edited;
      }
      _variantCutRuns = [];
      _variantCutApproved = false;
      _cutRevision++;
    });
    _listRevision.value++;
  }
}
