import 'package:material_ui/material_ui.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/session/session_read_scope.dart';

class LayerRollJournalButton extends StatelessWidget {
  const LayerRollJournalButton(
      {super.key,
      required this.order,
      required this.apparatus,
      required this.stage,
      required this.allowWrite,
      this.history = false});
  final String order, apparatus, stage;
  final bool allowWrite, history;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        icon: const Icon(Icons.straighten),
        label: Text(context.l10n.productionText('worker.roll_meter.title')),
        onPressed: () => showDialog<void>(
            context: context, builder: (_) => _JournalDialog(button: this)),
      );
}

/// Start has committed. Prompt only for different specifications of the same layer.
Future<void> showMixedRollJournalAfterStart(
  BuildContext context, {
  required String order,
  required String apparatus,
  required String stage,
  required Set<String> scanned,
  required bool Function() isCurrent,
}) async {
  final scope = currentSessionReadScope();
  LayerRollJournal journal;
  try {
    journal = await MobileApi.instance
        .layerRollJournal(order: order, apparatus: apparatus, stage: stage);
  } catch (_) {
    // The worker can reopen the journal from the order after a failed read.
    return;
  }
  if (!context.mounted ||
      scope != currentSessionReadScope() ||
      !isCurrent() ||
      ModalRoute.of(context)?.isCurrent != true ||
      !journal.canMount) {
    return;
  }
  final barcodes = scanned.map((s) => s.trim().toUpperCase()).toSet();
  final specs = <int, Set<(String, int)>>{};
  for (final roll in journal.rolls) {
    if (barcodes.contains(roll.barcode.toUpperCase()) &&
        journal.latest(roll.layer) == null) {
      specs.putIfAbsent(roll.layer, () => {}).add((roll.material, roll.micron));
    }
  }
  if (!specs.values.any((options) => options.length > 1)) return;
  await showDialog<void>(
      context: context,
      builder: (_) => _JournalDialog(
          button: LayerRollJournalButton(
              order: order,
              apparatus: apparatus,
              stage: stage,
              allowWrite: true),
          initial: journal));
}

class _JournalDialog extends StatefulWidget {
  const _JournalDialog({required this.button, this.initial});
  final LayerRollJournal? initial;
  final LayerRollJournalButton button;
  @override
  State<_JournalDialog> createState() => _JournalDialogState();
}

class _JournalDialogState extends State<_JournalDialog> {
  late final _scope = currentSessionReadScope();
  LayerRollJournal? _journal;
  bool _busy = false;
  String? _error;
  String t(String key) => context.l10n.productionText('worker.roll_meter.$key');
  String meters(int mm) =>
      '${formatQuantity(mm / 1000, decimalPlaces: 3, trimTrailingZeros: true)} m';

  String quantity(double value) =>
      formatQuantity(value, decimalPlaces: 3, trimTrailingZeros: true);

  String weight(double? kg) => kg == null ? '—' : '${quantity(kg)} kg';

  List<Widget> mixDetails(RuntimeMixEstimate mix) {
    final input = mix.inputRoll;
    return [
      Text(t('mix'), style: Theme.of(context).textTheme.titleMedium),
      Text('${t('per_1000')} ${weight(mix.kgPer1000m)}'),
      Text('${t('net_m')} ${quantity(mix.netOrderM)} m'),
      Text('${t('production_m')} ${quantity(mix.productionOrderM)} m'),
      if (input != null) ...[
        Text('${t('input')} ${quantity(input.meters)} m'),
        for (final (i, kg) in input.layersKg.indexed)
          Text('${t('layer')} ${i + 1} · ${weight(kg)}'),
        Text('${t('adhesive')} ${weight(input.adhesiveKg)}'),
        Text('${t('total')} ${weight(input.totalKg)}'),
      ],
    ];
  }

  @override
  void initState() {
    super.initState();
    _journal = widget.initial;
    if (_journal == null) _load();
  }

  Future<void> _load({Map<String, dynamic>? mark}) async {
    if (_busy || _scope != currentSessionReadScope()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final j = await MobileApi.instance.layerRollJournal(
          order: widget.button.order,
          apparatus: widget.button.apparatus,
          stage: widget.button.stage,
          history: widget.button.history,
          mark: mark);
      if (mounted && _scope == currentSessionReadScope()) {
        setState(() => _journal = j);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _journal = null;
          _error = t('reload');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mark(int layer, String? next, {bool checkpoint = false}) async {
    final j = _journal!;
    final last = j.latest(layer);
    final counter = await showDialog<int>(
        context: context,
        builder: (_) => _CounterDialog(
            title: checkpoint ? t('checkpoint') : next ?? t('finish'),
            previous: last?.barcode == null
                ? null
                : last!.counterMm + (checkpoint ? 1 : 0)));
    if (!mounted || counter == null || _scope != currentSessionReadScope()) {
      return;
    }
    await _load(mark: {
      'session_id': j.session,
      'layer': layer,
      'barcode': next,
      if (checkpoint) 'checkpoint': true,
      'counter_mm': counter,
      'expected_revision': last?.revision ?? 0
    });
  }

  @override
  Widget build(BuildContext context) {
    final j = _scope == currentSessionReadScope() ? _journal : null;
    final layers = <(String, int)>{
      ...?j?.rolls.map((r) => ('', r.layer)),
      ...?j?.readings
          .map((r) => (widget.button.history ? r.stage : '', r.layer))
    }.toList()
      ..sort(
          (a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1));
    return AlertDialog(
        title: Text(t('title')),
        scrollable: true,
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                TextButton(
                    onPressed: _busy ? null : () => _load(),
                    child: Text(_error!)),
              if (j?.mixEstimate case final mix?) ...mixDetails(mix),
              if (j != null && layers.isEmpty && j.mixEstimate == null)
                Text(t('empty')),
              if (j != null)
                for (final (stage, layer) in layers) ...[
                  if (stage.isNotEmpty) Text(stage),
                  Text(
                      '${t('layer')} $layer · ${t('total')} ${meters(j.totalMm(layer, stage: widget.button.history ? stage : null))}',
                      style: Theme.of(context).textTheme.titleMedium),
                  if (j.readings.any((r) =>
                      r.layer == layer &&
                      r.usedMm != null &&
                      (!widget.button.history || r.stage == stage)))
                    Text(
                        '${t('film_kg')} ${weight(j.totalEstimatedKg(layer, stage: widget.button.history ? stage : null))}'),
                  for (final r in j.readings.where((r) =>
                      r.layer == layer &&
                      r.barcode != null &&
                      (!widget.button.history || r.stage == stage)))
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                            '${r.material} ${r.micron} µm · ${r.barcode}\n${meters(r.counterMm)} → ${r.usedMm == null ? t('mounted') : '${meters(r.counterMm + r.usedMm!)}\n${t('used')} ${meters(r.usedMm!)} · ${weight(r.estimatedKg)}'}')),
                  if (widget.button.allowWrite && j.canMount)
                    for (final r in j.rolls.where((r) =>
                        r.layer == layer &&
                        r.barcode != j.latest(layer)?.barcode))
                      TextButton(
                          onPressed:
                              _busy ? null : () => _mark(layer, r.barcode),
                          child: Text(
                              '${t('mount')} · ${r.material} ${r.micron} µm · ${r.barcode}')),
                  if (widget.button.allowWrite &&
                      j.canMount &&
                      j.supportsCheckpoint &&
                      j.latest(layer)?.barcode != null)
                    TextButton(
                        onPressed: _busy
                            ? null
                            : () => _mark(layer, j.latest(layer)!.barcode,
                                checkpoint: true),
                        child: Text(t('checkpoint'))),
                  if (widget.button.allowWrite &&
                      j.canClose &&
                      j.latest(layer)?.barcode != null)
                    TextButton(
                        onPressed: _busy ? null : () => _mark(layer, null),
                        child: Text(t('finish'))),
                ]
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel))
        ]);
  }
}

class _CounterDialog extends StatefulWidget {
  const _CounterDialog({required this.title, required this.previous});
  final String title;
  final int? previous;
  @override
  State<_CounterDialog> createState() => _CounterDialogState();
}

class _CounterDialogState extends State<_CounterDialog> {
  int? value;
  void _parse(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    final parts = text.split('.');
    int? mm;
    if (RegExp(r'^\d{1,10}(\.\d{1,3})?$').hasMatch(text)) {
      mm = int.parse(parts[0]) * 1000 +
          (parts.length == 1 ? 0 : int.parse(parts[1].padRight(3, '0')));
    }
    setState(() => value = mm != null &&
            mm <= 9000000000000 &&
            (widget.previous == null || mm >= widget.previous!)
        ? mm
        : null);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text(widget.title),
          content: TextField(
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText:
                      context.l10n.productionText('worker.roll_meter.counter'),
                  suffixText: 'm'),
              onChanged: _parse),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child:
                    Text(MaterialLocalizations.of(context).cancelButtonLabel)),
            FilledButton(
                onPressed:
                    value == null ? null : () => Navigator.pop(context, value),
                child: Text(MaterialLocalizations.of(context).okButtonLabel)),
          ]);
}
