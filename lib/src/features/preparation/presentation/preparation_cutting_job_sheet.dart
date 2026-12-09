import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/display/app_info_row.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../models/preparation_cutting_work.dart';
import '../models/preparation_models.dart';
import 'widgets/preparation_cutting_order_summary.dart';

String cuttingJobTitle(PreparationCuttingJob job) =>
    '${job.plan.material} · ${job.plan.micron} µm · ${preparationCuttingNumber(job.plan.width)} mm';

String preparationCuttingStatus(PreparationCuttingJob job) =>
    switch (job.status) {
      'pending' when job.plan.formula == null => 'Formula kerak',
      'in_progress' => 'Ishda',
      'paused' => 'Pauzada',
      'completed' => 'Yopilgan',
      _ => 'Navbatda',
    };

String cuttingWorkError(Object error) => error is MobileApiException
    ? error.message
    : 'Ma’lumotni olib bo‘lmadi. Qayta urinib ko‘ring.';

class PreparationCuttingJobSheet extends StatefulWidget {
  const PreparationCuttingJobSheet({
    super.key,
    required this.job,
    required this.canStart,
    required this.onChanged,
    this.readOnly = false,
    this.onEdit,
  });

  final PreparationCuttingJob job;
  final bool canStart;
  final Future<void> Function() onChanged;
  final bool readOnly;
  final VoidCallback? onEdit;

  @override
  State<PreparationCuttingJobSheet> createState() =>
      _PreparationCuttingJobSheetState();
}

class _PreparationCuttingJobSheetState
    extends State<PreparationCuttingJobSheet> {
  final _scope = currentSessionReadScope();
  late var _job = widget.job;
  bool _busy = false;
  bool _stale = false;
  String? _error;

  bool get _current => mounted && _scope == currentSessionReadScope();

  Future<void> _run(String action) async {
    if (!_current || _busy || _stale) return;
    if (_job.plan.formula == null &&
        (action == 'start' || action == 'resume')) {
      return;
    }
    final report = action == 'remainder' || action == 'complete';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final inputs = report
          ? await showWorkerActionSheet<Map<String, Object?>>(
              context: context,
              builder: (_) => _CuttingReportSheet(
                  job: _job, complete: action == 'complete'),
            )
          : const <String, Object?>{};
      if (!_current || inputs == null) return;
      final command = <String, Object?>{
        'action': action,
        'revision': _job.revision,
        ...inputs,
      };
      final requestId = sha256.convert(utf8.encode(jsonEncode(command)));
      final next = await MobileApi.instance.preparationCuttingAction(_job.id, {
        ...command,
        'request_id': 'cut-$requestId',
      });
      if (!_current) return;
      setState(() => _job = next);
      unawaited(widget.onChanged());
    } catch (error) {
      if (!_current) return;
      setState(() {
        _error = cuttingWorkError(error);
        _stale = error is MobileApiException &&
            (error.statusCode == 403 || error.statusCode == 409);
      });
      if (_stale) unawaited(widget.onChanged());
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSession.instance.revision,
        builder: (_, __) {
          if (!_current) return const SizedBox.shrink();
          final plan = _job.plan;
          final theme = Theme.of(context);
          final n = preparationCuttingNumber;
          final completion = _job.completion;
          final formula = plan.formula;
          final paused = _job.status == 'paused';
          final owner = _job.workerId == AppSession.instance.profile?.ref;
          final l10n = context.l10n;
          final children = <Widget>[
            if (widget.readOnly) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Rulon #${_job.id}',
                    style: theme.textTheme.titleLarge),
                subtitle: Text(preparationCuttingStatus(_job)),
                trailing: widget.onEdit == null
                    ? null
                    : TextButton.icon(
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Tahrirlash'),
                        onPressed: widget.onEdit,
                      ),
              ),
              const SizedBox(height: 8),
            ],
            _CuttingJobSetupCard(plan: plan),
            const SizedBox(height: 8),
            if (formula != null) ...[
              _CuttingJobFormulaCard(formula: formula),
              const SizedBox(height: 8),
            ],
            AppSegmentSurfaceCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Buyurtmalar', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    for (final (index, order) in plan.orders.indexed) ...[
                      if (index > 0) const Divider(height: 12),
                      PreparationCuttingOrderSummary(
                          label: order.label,
                          lanes: order.lanes,
                          width: order.width,
                          metres: order.metres,
                          detailed: true),
                    ],
                    if (plan.variants.isNotEmpty) ...[
                      const Divider(height: 16),
                      Text('Variantlar', style: theme.textTheme.titleSmall),
                    ],
                    for (final (index, variant) in plan.variants.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(variant.orderId == null
                            ? '${_variantLabel(plan, index)} · ${n(variant.lanes)} × ${n(variant.metresPerLane)} m'
                            : '${_variantLabel(plan, index)} · ${n(variant.lanes)} × ${n(variant.metresPerLane)} m'
                                ' · ${n(plan.parentMetres - variant.metresPerLane)} m da bobinani almashtiring'),
                      ),
                  ]),
            ),
            const SizedBox(height: 8),
            if (completion != null) ...[
              const SizedBox(height: 12),
              Text('Amalda ishlab chiqarilgan rulonlar',
                  style: Theme.of(context).textTheme.titleMedium),
              for (final roll in completion.rolls)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(roll.orderId != null
                      ? plan.orders
                          .firstWhere((order) => order.id == roll.orderId)
                          .label
                      : _variantLabel(plan, roll.variantIndex!)),
                  trailing: Text('${n(roll.metres)} m'),
                ),
              Text(
                  'Jami astatka: ${n(_job.reportedRemainder + completion.remainder)} m'),
              if (completion.note.isNotEmpty) Text(completion.note),
            ] else ...[
              if (formula == null)
                const Text('Shnek formulasi biriktirilmagan.')
              else if (!widget.readOnly &&
                  _job.status == 'pending' &&
                  !widget.canStart)
                const Text('Navbat boshidagi bichim tugagach boshlash mumkin.'),
              if (_job.reportedRemainder > 0)
                Text('Topshirilgan astatka: ${n(_job.reportedRemainder)} m'),
              if (!widget.readOnly && _job.status == 'pending')
                WorkerSheetActionButton(
                  primary: true,
                  icon: Icons.play_arrow_rounded,
                  onPressed:
                      formula != null && widget.canStart && !_busy && !_stale
                          ? () => _run('start')
                          : null,
                  label: l10n.productionText('worker.action.start'),
                )
              else if (!widget.readOnly && owner) ...[
                WorkerSheetActionButton(
                  icon: paused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_circle_outline,
                  onPressed: _busy || _stale || (paused && formula == null)
                      ? null
                      : () => _run(paused ? 'resume' : 'pause'),
                  label: l10n.productionText(
                    paused ? 'worker.action.resume' : 'worker.action.pause',
                  ),
                ),
                const SizedBox(height: 8),
                WorkerSheetActionButton(
                  icon: Icons.assignment_outlined,
                  onPressed: _busy || _stale ? null : () => _run('remainder'),
                  label: l10n.productionText('worker.stage.astatka.submit'),
                ),
                const SizedBox(height: 8),
                WorkerSheetActionButton(
                  primary: true,
                  icon: Icons.logout_rounded,
                  onPressed: _busy || _stale ? null : () => _run('complete'),
                  label: l10n.productionText('worker.action.complete'),
                ),
              ] else if (!widget.readOnly)
                const Text('Bu bichimni boshqa ishchi boshlagan.'),
            ],
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ];
          if (widget.readOnly) {
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: children,
            );
          }
          return WorkerActionSheetBody(children: children);
        },
      );
}

class _CuttingJobSetupCard extends StatelessWidget {
  const _CuttingJobSetupCard({required this.plan});

  final PreparationCuttingPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = preparationCuttingNumber;
    return AppSegmentSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Apparat og‘zini sozlash', style: theme.textTheme.titleSmall),
          Text('${n(plan.width)} mm', style: theme.textTheme.headlineSmall),
          if (plan.extraWidth > 0)
            Text(
              'Kadrlar eni ${n(plan.width - plan.extraWidth)} mm'
              ' + qo‘shimcha ${n(plan.extraWidth)} mm',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          const Divider(height: 16),
          AppInfoRow(
              label: 'Xomashyo turi', value: plan.material, labelWidth: 132),
          AppInfoRow(
              label: 'Qalinlik', value: '${plan.micron} µm', labelWidth: 132),
          AppInfoRow(
            label: 'Keng rulon metraji',
            value: '${n(plan.parentMetres)} m',
            labelWidth: 132,
          ),
        ],
      ),
    );
  }
}

class _CuttingJobFormulaCard extends StatelessWidget {
  const _CuttingJobFormulaCard({required this.formula});

  final PreparationCuttingFormula formula;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppSegmentSurfaceCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        leading: const Icon(Icons.functions_rounded),
        title: Text(formula.name, style: text.titleSmall),
        subtitle: Text('Shnek formulasi', style: text.bodySmall),
        children: [
          if (formula.code.isNotEmpty)
            Text('Formula kodi: ${formula.code}', style: text.bodySmall),
          if (formula.additives.isNotEmpty) ...[
            const Divider(height: 16),
            Text('Umumiy qo‘shimchalar', style: text.titleSmall),
            Text('Butun tayyor aralashmadan', style: text.bodySmall),
            for (final line in formula.additives)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${line.name.isEmpty ? line.itemCode : line.name}'
                  ' · ${preparationDisplay(line.percent)}%',
                  style: text.bodyMedium,
                ),
              ),
          ],
          for (final screw in formula.screws) ...[
            const Divider(height: 16),
            Text(
              [
                'Shnek ${screw.name}',
                if (screw.sharePercent case final share?)
                  '${preparationDisplay(share)}%',
              ].join(' · '),
              style: text.titleSmall,
            ),
            for (final (index, line) in screw.lines.indexed) ...[
              if (screw.lines.any((item) => item.additive) &&
                  (index == 0 ||
                      line.additive != screw.lines[index - 1].additive))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    line.additive
                        ? 'Qo‘shimcha · shnek aralashmasidan'
                        : 'Asosiy seriyo nisbati',
                    style: text.labelLarge,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${line.name.isEmpty ? line.itemCode : line.name}'
                  ' · ${preparationDisplay(line.percent)}%',
                  style: text.bodyMedium,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

String _variantLabel(PreparationCuttingPlan plan, int index) {
  final variant = plan.variants[index];
  final label = variant.orderId == null
      ? ''
      : ' · ${plan.orders.firstWhere((order) => order.id == variant.orderId).label}';
  return 'Variant ${index + 1}$label · ${preparationCuttingNumber(variant.width)} mm';
}

class _CuttingReportSheet extends StatefulWidget {
  const _CuttingReportSheet({required this.job, required this.complete});

  final PreparationCuttingJob job;
  final bool complete;

  @override
  State<_CuttingReportSheet> createState() => _CuttingReportSheetState();
}

class _CuttingReportSheetState extends State<_CuttingReportSheet> {
  final _form = GlobalKey<FormState>();
  final _remainder = TextEditingController();
  final _note = TextEditingController();
  final _rolls = <TextEditingController>[];
  late final _outputs = [
    for (final order in widget.job.plan.orders)
      (label: order.label, orderId: order.id, variantIndex: null as int?),
    for (final (index, _) in widget.job.plan.variants.indexed)
      (
        label: _variantLabel(widget.job.plan, index),
        orderId: null as String?,
        variantIndex: index
      ),
  ];
  final _selected = <int>[];
  String? _error;

  bool get _canAddRolls => widget.complete && widget.job.plan.formula != null;

  @override
  void dispose() {
    _remainder.dispose();
    _note.dispose();
    for (final roll in _rolls) {
      roll.dispose();
    }
    super.dispose();
  }

  double? _decimal(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (widget.complete && _rolls.isEmpty && _note.text.trim().isEmpty) {
      setState(() => _error = _canAddRolls
          ? 'Rulon qo‘shing yoki rulon chiqmaganini izohlang.'
          : 'Ishni yopish sababini yozing.');
      return;
    }
    Navigator.of(context).pop(<String, Object?>{
      'remainder_m': _decimal(_remainder.text)!,
      'note': _note.text.trim(),
      'rolls': [
        for (final (index, controller) in _rolls.indexed)
          {
            if (_outputs[_selected[index]].orderId case final id?)
              'order_id': id,
            if (_outputs[_selected[index]].variantIndex case final i?)
              'variant_index': i,
            'metres': _decimal(controller.text)!,
          },
      ],
    });
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: WorkerActionSheetBody(
          children: [
            Text(widget.complete ? 'Ishni tugatish' : 'Astatka topshirish',
                style: Theme.of(context).textTheme.titleLarge),
            if (_canAddRolls) ...[
              const SizedBox(height: 12),
              for (final (index, roll) in _rolls.indexed)
                Padding(
                  key: ObjectKey(roll),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(children: [
                    DropdownButtonFormField<int>(
                      initialValue: _selected[index],
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Buyurtma yoki variant'),
                      items: [
                        for (final (i, output) in _outputs.indexed)
                          DropdownMenuItem(
                              value: i,
                              child: Text(output.label,
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (value) {
                        if (value != null) _selected[index] = value;
                      },
                    ),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: TextFormField(
                            controller: roll,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'Rulon metraji', suffixText: 'm'),
                            validator: (value) {
                              final n = _decimal(value);
                              return n != null && n.isFinite && n > 0
                                  ? null
                                  : 'Musbat metraj kiriting';
                            },
                          )),
                          IconButton(
                            tooltip: 'Rulonni olib tashlash',
                            onPressed: () {
                              setState(() {
                                _rolls.removeAt(index);
                                _selected.removeAt(index);
                              });
                              WidgetsBinding.instance
                                  .addPostFrameCallback((_) => roll.dispose());
                            },
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ]),
                  ]),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _rolls.length >= 500
                      ? null
                      : () => setState(() {
                            _rolls.add(TextEditingController());
                            _selected.add(0);
                          }),
                  icon: const Icon(Icons.add),
                  label: const Text('Rulon qo‘shish'),
                ),
              ),
            ],
            TextFormField(
              controller: _remainder,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: widget.complete ? 'Yakuniy astatka' : 'Astatka',
                suffixText: 'm',
                helperText: widget.complete
                    ? 'Hozir topshiriladigan qoldiq. Qolmagan bo‘lsa 0 yozing.'
                    : null,
                helperMaxLines: 2,
              ),
              validator: (value) {
                final n = _decimal(value);
                return n != null &&
                        n.isFinite &&
                        (widget.complete ? n >= 0 : n > 0)
                    ? null
                    : 'Astatka metrajini kiriting';
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'Izoh'),
            ),
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 8),
            WorkerSheetActionButton(
              primary: true,
              icon: Icons.check_rounded,
              onPressed: _submit,
              label: widget.complete ? 'Tugatish' : 'Topshirish',
            ),
          ],
        ),
      );
}
