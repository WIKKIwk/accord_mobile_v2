part of '../production_orders_screen.dart';

extension _HadavoyEditor on _PreparationOrdersListState {
  ValueChanged<int?>? _hadavoyEditor(_MicronRun cut, CuttingLimits limits) {
    if (_metreEditor(cut) == null) return null;
    return (index) => _editHadavoy(cut, limits, index);
  }

  Future<void> _editHadavoy(
      _MicronRun cut, CuttingLimits limits, int? index) async {
    final run = cut.run;
    final old = index == null ? null : run.variants[index];
    final occupied = run.width - (old?.width ?? 0);
    final available = limits.maximum - occupied;
    final shortage = limits.minimum - occupied;
    final revision = _cutRevision;
    bool current() =>
        _current &&
        _cutDataReady &&
        revision == _cutRevision &&
        _submittingCutId == null &&
        (_activeCut ?? _manualCutDraft) == cut;
    if (!current()) return;
    final widths = {
      for (final group in _manualGroups(run))
        if (group.orderId case final key?) key: group.width
    };
    CuttingRun change(CuttingVariant? lane) {
      final stock = run.hadavoy.toList();
      if (old == null) {
        stock.add(lane!);
      } else if (lane == null) {
        stock.remove(old);
      } else {
        stock[stock.indexOf(old)] = lane;
      }
      return run.withHadavoy(stock, widths);
    }

    String number(double n) =>
        n.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
    double? positive(String input) {
      final raw = input.trim().replaceAll(',', '.');
      if (!RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(raw)) return null;
      final n = double.tryParse(raw);
      return n != null && n.isFinite && n > 0 && n < 1e12 ? n : null;
    }

    var width = old == null ? '' : number(old.width);
    final initial = old?.metres ?? run.metres;
    var metres = number(initial);
    final result = await showModalBottomSheet<CuttingRun>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ValueListenableBuilder<int>(
        valueListenable: _listRevision,
        builder: (_, __, ___) => StatefulBuilder(builder: (ctx, update) {
          final valid = current();
          final w = positive(width);
          final m = metres == number(initial) ? initial : positive(metres);
          final tooWide = w != null && w > available + 1e-7;
          final changed = old == null || w != old.width || m != old.metres;
          final preview = !valid || w == null || m == null || tooWide
              ? null
              : change(CuttingVariant.hadavoy(w, m));
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: DetailSheet(children: [
              DetailSheetHeader(
                icon: Icons.straighten,
                iconColor: Theme.of(ctx).hadavoyText,
                iconBackground: Theme.of(ctx).hadavoySurface,
                title: old == null
                    ? 'Hadavoy kadr qo‘shish'
                    : 'Hadavoy kadrni tahrirlash',
                subtitle: [
                  'Bo‘sh en · ${_cutNumber(available)} mm',
                  if (shortage > 1e-7)
                    'Minimumga ${_cutNumber(shortage)} mm kerak',
                ].join('  ·  '),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('hadavoy-width'),
                initialValue: width,
                autofocus: old == null,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Eni',
                  suffixText: 'mm',
                  border: const OutlineInputBorder(),
                  errorText: tooWide
                      ? 'Ko‘pi bilan ${_cutNumber(available)} mm'
                      : w == null && width.isNotEmpty
                          ? 'Musbat en kiriting'
                          : null,
                ),
                onChanged: (value) => update(() => width = value),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('hadavoy-metres'),
                initialValue: metres,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Metraji',
                  suffixText: 'm',
                  border: const OutlineInputBorder(),
                  errorText: m == null ? 'Musbat metraj kiriting' : null,
                ),
                onChanged: (value) => update(() => metres = value),
              ),
              const SizedBox(height: 12),
              if (!valid)
                const Text('Bichim yangilandi. Kadrni qayta tekshiring.'),
              if (preview != null) ...[
                Text('Keng rulon · ${_cutNumber(preview.metres)} m'),
                Text('Jami astatka · ${_cutNumber(preview.overrunMetres)} m'),
                if (_overVariantLimit(preview))
                  Text(
                      'Variant limiti ${_cutNumber(preparationVariantLimit(_cutSettings))} m. Topshirish uchun metrajni moslang.',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
              ],
              const SizedBox(height: 12),
              Row(children: [
                if (old != null)
                  IconButton(
                    tooltip: 'Hadavoy kadrni o‘chirish',
                    color: Theme.of(ctx).colorScheme.error,
                    onPressed:
                        valid ? () => Navigator.pop(sheet, change(null)) : null,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                Expanded(
                  child: AppDialogActionRow(
                    cancelLabel: 'Bekor qilish',
                    confirmLabel: old == null ? 'Qo‘shish' : 'Saqlash',
                    onCancel: () => Navigator.pop(sheet),
                    onConfirm: preview == null || !changed
                        ? null
                        : () => Navigator.pop(sheet, preview),
                  ),
                ),
              ]),
            ]),
          );
        }),
      ),
    );
    if (result != null && current()) _applyCutEdit(cut, result);
  }
}
