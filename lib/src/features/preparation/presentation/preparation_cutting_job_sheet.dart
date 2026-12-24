import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/native_bluetooth_printer.dart';
import '../../../core/print_service.dart';
import '../../../core/print_transport.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/display/app_info_row.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../shared/presentation/progress_printer_picker.dart';
import '../../shared/models/app_models.dart' show UserRole;
import '../models/preparation_cutting_work.dart';
import '../models/preparation_models.dart';
import 'widgets/preparation_cut_layout.dart';
import 'widgets/preparation_cutting_order_picker.dart';
import 'widgets/preparation_cutting_order_summary.dart';
import 'widgets/preparation_correction.dart';

String cuttingJobTitle(PreparationCuttingJob job) =>
    '${job.plan.material} · ${job.plan.micron} µm · ${preparationCuttingNumber(job.plan.width)} mm';

String cuttingJobSubtitle(PreparationCuttingJob job) {
  final completion = job.completion;
  if (completion != null) {
    return '${completion.rolls.length} ta rulon · ${preparationCuttingNumber(completion.totalMetres)} m';
  }
  return '${job.plan.orders.length} ta buyurtma · ${preparationCuttingStatus(job)}';
}

String preparationCuttingStatus(PreparationCuttingJob job) =>
    switch (job.controlState) {
      'frozen' => 'Muzlatilgan',
      'freeze_requested' => 'Muzlatish so‘ralgan',
      'early_close_requested' => 'Erta yopish so‘ralgan',
      'early_closed' => 'Muammo bilan erta yopilgan',
      'cancelled' => 'Bekor qilingan',
      _ => switch (job.status) {
          'pending' when job.plan.formula == null => 'Formula kerak',
          'in_progress' => 'Ishda',
          'paused' when job.rollDetached == true => 'Rulon yechilgan',
          'paused' => 'Pauzada',
          'completed' => 'Yopilgan',
          _ => 'Navbatda',
        },
    };

String cuttingWorkError(Object error) => error is MobileApiException
    ? error.message
    : 'Ma’lumotni olib bo‘lmadi. Qayta urinib ko‘ring.';

Future<void> printPreparationCuttingLabel(
  GScaleMaterialReceiptPrintResponse label,
  BluetoothPrinterProfile printer,
) async {
  if (!label.ok) throw StateError('Etiketka ma’lumoti olinmadi.');
  final result = await PrintService.printRps(
    label.toRollLabelPrintRequest(),
    bluetoothPrinter: printer,
    transport: PrintTransport.bluetooth,
  );
  if (!result.ok) throw StateError('Printer chop etishni tasdiqlamadi.');
}

enum PreparationCuttingAction {
  start('start', 'worker.action.start', Icons.play_arrow_rounded),
  pause('pause', 'worker.action.pause', Icons.pause_circle_outline),
  resume('resume', 'worker.action.resume', Icons.play_arrow_rounded),
  detachRoll(
      'detach_roll', 'worker.action.detach_roll', Icons.unarchive_rounded),
  remainder(
      'remainder', 'worker.stage.astatka.submit', Icons.assignment_outlined),
  complete('complete', 'worker.action.complete', Icons.logout_rounded);

  const PreparationCuttingAction(this.command, this.labelKey, this.icon);

  final String command, labelKey;
  final IconData icon;

  bool isAllowed(PreparationCuttingJob job, {bool isQueueHead = false}) {
    final session = AppSession.instance;
    final profile = session.operationalProfile;
    if (!session.isLoggedIn ||
        profile?.role != UserRole.tayyorlovIshchisi ||
        job.completion != null ||
        (job.controlState != 'active' &&
            !(job.releaseRequested && this == detachRoll))) {
      return false;
    }
    final hasFormula = job.plan.formula != null;
    final ownsJob = job.workerId == profile!.ref;
    final running = ownsJob && job.status == 'in_progress';
    final paused = ownsJob && job.status == 'paused';
    return switch (this) {
      start => job.status == 'pending' &&
          job.workerId == null &&
          isQueueHead &&
          hasFormula,
      pause => running,
      resume => paused && isQueueHead && hasFormula,
      detachRoll =>
        (running || paused) && hasFormula && job.rollDetached != true,
      remainder || complete => running || paused,
    };
  }
}

List<PreparationCuttingAction> preparationCuttingMenuActions(
  PreparationCuttingJob job,
) {
  return [
    if (PreparationCuttingAction.pause.isAllowed(job))
      PreparationCuttingAction.pause,
    if ((job.status == 'paused' || job.releaseRequested) &&
        PreparationCuttingAction.detachRoll.isAllowed(job))
      PreparationCuttingAction.detachRoll,
    if (PreparationCuttingAction.remainder.isAllowed(job))
      PreparationCuttingAction.remainder,
  ];
}

class PreparationCuttingJobSheet extends StatefulWidget {
  const PreparationCuttingJobSheet({
    super.key,
    required this.job,
    required this.canStart,
    required this.onChanged,
    this.onCommitted,
    this.readOnly = false,
    this.onEdit,
    this.editLabel = 'Tahrirlash',
    this.initialAction,
    this.warehouse,
    this.queue,
  });

  final PreparationCuttingJob job;
  final bool canStart;
  final ValueListenable<List<PreparationCuttingJob>>? queue;
  final Future<void> Function() onChanged;
  final void Function(PreparationCuttingJob)? onCommitted;
  final bool readOnly;
  final VoidCallback? onEdit;
  final String editLabel;
  final PreparationCuttingAction? initialAction;
  final PreparationCuttingWarehouse? warehouse;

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
  bool _printing = false;
  String? _error;
  ({Map<String, Object?> command, BluetoothPrinterProfile? printer})? _pending;

  bool get _current => mounted && _scope == currentSessionReadScope();
  bool get _queueHead => widget.queue == null
      ? widget.canStart
      : preparationCanOpen(widget.queue!.value, _job.id);
  bool get _actionsBlocked => _busy || _stale || _pending != null || _printing;

  @override
  void initState() {
    super.initState();
    widget.queue?.addListener(_queueChanged);
    if (widget.initialAction case final action?) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => unawaited(_run(action)));
    }
  }

  @override
  void dispose() {
    widget.queue?.removeListener(_queueChanged);
    super.dispose();
  }

  void _queueChanged() {
    if (!_current || _busy || _pending != null) return;
    final row =
        widget.queue?.value.where((row) => row.id == _job.id).firstOrNull;
    setState(() {
      if (row == null && _job.completion == null) {
        _stale = true;
        _error = 'Bichim holati o‘zgardi. Navbatni qayta oching.';
      } else if (row != null && row.revision > _job.revision) {
        _job = row;
        _stale = false;
        _error = null;
      }
    });
  }

  Future<Map<String, Object?>?> _buildCommand(
    PreparationCuttingAction action,
  ) async {
    final report = switch (action) {
      PreparationCuttingAction.remainder => _CuttingReport.remainder,
      PreparationCuttingAction.detachRoll => _CuttingReport.detachRoll,
      PreparationCuttingAction.complete => _CuttingReport.complete,
      _ => null,
    };
    final inputs = report == null
        ? const <String, Object?>{}
        : await showWorkerOrderDetailSheet<Map<String, Object?>>(
            context: context,
            builder: (_) => _CuttingReportSheet(
              job: _job,
              report: report,
              warehouseName: widget.warehouse?.name ?? _job.plan.warehouse,
            ),
          );
    if (inputs == null) return null;
    return <String, Object?>{
      'action': action.command,
      'revision': _job.revision,
      ...inputs,
      if ((inputs['rolls'] as List?)?.isNotEmpty == true &&
          widget.warehouse != null)
        'warehouse_id': widget.warehouse!.id,
    };
  }

  Future<BluetoothPrinterProfile?> _pickBluetoothPrinter() async =>
      (await pickProgressPrinter(context, bluetoothOnly: true))
          ?.bluetoothPrinter;

  Future<void> _run([PreparationCuttingAction? action]) async {
    if (!_current || widget.readOnly || _busy || _stale || _printing) {
      return;
    }
    final pending = _pending;
    if (action == null && pending == null) return;
    if (action != null && pending != null) return;
    if (action != null && !action.isAllowed(_job, isQueueHead: _queueHead)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final command = pending?.command ?? await _buildCommand(action!);
      if (!_current || command == null) return;
      var printer = pending?.printer;
      if (pending == null) {
        if ((command['rolls'] as List?)?.isNotEmpty == true) {
          printer = await _pickBluetoothPrinter();
          if (!_current || printer == null) return;
          command['bluetooth_printer'] = {
            'printer': printer.printer,
            'print_mode': printer.printMode,
          };
        }
        final requestId = sha256.convert(utf8.encode(jsonEncode(command)));
        command['request_id'] = 'cut-$requestId';
        _pending = (command: command, printer: printer);
      }
      final result =
          await MobileApi.instance.preparationCuttingAction(_job.id, command);
      if (!_current) return;
      setState(() {
        _pending = null;
        _job = result.job;
      });
      if (widget.onCommitted case final committed?) {
        committed(result.job);
      } else {
        unawaited(widget.onChanged());
      }
      if (printer != null) {
        await _printRoll(printer: printer, label: result.label);
      }
    } catch (error) {
      if (!_current) return;
      setState(() {
        final status = error is MobileApiException ? error.statusCode : null;
        if (status != null &&
            status >= 400 &&
            status < 500 &&
            !const {408, 425, 429}.contains(status)) {
          _pending = null;
        }
        _error = _pending == null
            ? cuttingWorkError(error)
            : 'Natija tasdiqlanmadi. Shu amalni qayta tekshiring.';
        _stale = const {401, 403, 404, 409}.contains(status);
      });
      if (_stale) unawaited(widget.onChanged());
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _printRoll({
    required BluetoothPrinterProfile printer,
    required GScaleMaterialReceiptPrintResponse? label,
  }) async {
    if (!_current || _printing) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _printing = true);
    try {
      if (label == null) throw StateError('Etiketka ma’lumoti olinmadi.');
      await printPreparationCuttingLabel(label, printer);
      if (_current) {
        messenger.showSnackBar(
            const SnackBar(content: Text('Etiketka chop etildi.')));
      }
    } catch (error) {
      if (_current) {
        final message = error is MobileApiException ? error.message : '';
        messenger.showSnackBar(SnackBar(
          content: Text(message.isEmpty
              ? 'Rulon omborda saqlandi, etiketka chop etilmadi.'
              : message),
        ));
      }
    } finally {
      if (_current) setState(() => _printing = false);
    }
  }

  Widget _actionButton(PreparationCuttingAction action,
      {bool primary = false}) {
    return WorkerSheetActionButton(
      primary: primary,
      icon: switch (action) {
        PreparationCuttingAction.start ||
        PreparationCuttingAction.resume =>
          action.icon,
        _ => null,
      },
      style: workerOrderActionStyle,
      onPressed: _actionsBlocked ? null : () => _run(action),
      label: context.l10n.productionText(action.labelKey),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSession.instance.revision,
        builder: (_, __) {
          if (!_current) {
            return widget.readOnly
                ? const SizedBox.shrink()
                : const WorkerOrderDetailHeader(title: '');
          }
          final plan = _job.plan;
          final theme = Theme.of(context);
          final n = preparationCuttingNumber;
          final completion = _job.completion;
          final formula = plan.formula;
          final owner = _job.workerId == AppSession.instance.operationalProfile?.ref;
          final firstAction = _job.releaseRequested
              ? PreparationCuttingAction.detachRoll
              : switch (_job.status) {
                  'pending' => PreparationCuttingAction.start,
                  'in_progress' => PreparationCuttingAction.detachRoll,
                  'paused' => PreparationCuttingAction.resume,
                  _ => null,
                };
          final canUseFirst = firstAction?.isAllowed(
                _job,
                isQueueHead: _queueHead,
              ) ==
              true;
          final canFinish = PreparationCuttingAction.complete.isAllowed(_job);
          final showActions = !widget.readOnly &&
              completion == null &&
              (canUseFirst || canFinish || _error != null);
          final gap = SizedBox(height: widget.readOnly ? 8 : 4);
          final children = <Widget>[
            if (!widget.readOnly && _job.controlNote.isNotEmpty)
              ListTile(
                title: Text(preparationCuttingStatus(_job)),
                subtitle:
                    _job.controlNote.isEmpty ? null : Text(_job.controlNote),
              ),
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
                        label: Text(widget.editLabel),
                        onPressed: widget.onEdit,
                      ),
              ),
              const SizedBox(height: 8),
            ],
            _CuttingJobSetupCard(
              plan: plan,
              readOnly: widget.readOnly,
              completed: completion != null,
            ),
            gap,
            if (widget.readOnly && formula != null) ...[
              _CuttingDetailCard(
                readOnly: true,
                padding: EdgeInsets.zero,
                child: _CuttingJobFormulaTile(formula: formula),
              ),
              gap,
            ],
            _CuttingJobOrdersCard(
              job: _job,
              readOnly: widget.readOnly,
              actions: showActions
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error case final error?) ...[
                          Text(error,
                              style: TextStyle(color: theme.colorScheme.error)),
                          if (_pending != null)
                            TextButton(
                              onPressed: _busy ? null : () => _run(),
                              child: const Text('Qayta tekshirish'),
                            ),
                          if (canUseFirst || canFinish)
                            const SizedBox(height: 8),
                        ],
                        if (_job.wire['can_cancel_start'] == true &&
                            _job.status == 'in_progress' && _job.workerId == AppSession.instance.operationalProfile?.ref)
                          PreparationCorrection(
                            apparatus: 'preparation', workId: _job.id.toString(),
                            occurrence: _job.revision.toString(), cancelStart: true,
                            identity: 'Bichim #${_job.id} · ${cuttingJobTitle(_job)}',
                            enabled: !_actionsBlocked, onChanged: widget.onChanged,
                          ),
                        if (canUseFirst || canFinish)
                          WorkerOrderActionRow(
                            first: canUseFirst
                                ? _actionButton(firstAction!,
                                    primary: !canFinish)
                                : null,
                            second: canFinish
                                ? _actionButton(
                                    PreparationCuttingAction.complete,
                                    primary: true,
                                  )
                                : null,
                          ),
                      ],
                    )
                  : null,
            ),
            gap,
            if (completion != null) ...[
              const SizedBox(height: 12),
              Text('Amalda ishlab chiqarilgan rulonlar',
                  style: Theme.of(context).textTheme.titleMedium),
              for (final roll in completion.rolls)
                preparationCuttingRollRow(_job.plan, roll),
              if (!_job.plan.manualCut)
                Text('Jami astatka: ${n(_job.actualRemainder)} m'),
              ...preparationRemainderRows(_job),
              if (completion.note.isNotEmpty) Text(completion.note),
            ] else ...[
              if (formula == null && widget.readOnly)
                const Text('Shnek formulasi biriktirilmagan.')
              else if (formula != null &&
                  !widget.readOnly &&
                  _job.status == 'pending' &&
                  !_queueHead)
                const Text('Navbat boshidagi bichim tugagach boshlash mumkin.'),
              if (_job.actualRemainder > 0) ...[
                ...preparationRemainderRows(_job),
                if (!_job.plan.manualCut)
                  Text('Topshirilgan astatka: ${n(_job.actualRemainder)} m'),
              ],
              if (!widget.readOnly && _job.status != 'pending' && !owner)
                const Text('Bu bichimni boshqa ishchi boshlagan.'),
            ],
          ];
          if (widget.readOnly) {
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: children,
            );
          }
          return WorkerOrderDetailViewport(
            builder: (context, controller) => SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkerOrderDetailHeader(
                    title: 'Rulon #${_job.id}',
                    subtitle: preparationCuttingStatus(_job),
                  ),
                  Expanded(
                    child: ListView(
                      controller: controller,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: children,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class _CuttingDetailCard extends StatelessWidget {
  const _CuttingDetailCard({
    required this.readOnly,
    this.padding = const EdgeInsets.all(14),
    required this.child,
  });

  final bool readOnly;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => readOnly
      ? AppSegmentSurfaceCard(padding: padding, child: child)
      : WorkerOrderDetailCard(padding: padding, child: child);
}

class _CuttingJobSetupCard extends StatelessWidget {
  const _CuttingJobSetupCard({
    required this.plan, required this.readOnly, required this.completed,
  });

  final bool completed;

  final PreparationCuttingPlan plan;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = preparationCuttingNumber;
    final formula = plan.formula;
    return _CuttingDetailCard(
      readOnly: readOnly,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!readOnly) ...[
            Text('Bichim sozlamalari', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
          ],
          Text('Apparat og‘zini sozlash',
              style: readOnly
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodySmall),
          Text('${n(plan.width)} mm', style: theme.textTheme.headlineSmall),
          if (plan.extraWidth > 0)
            Text(
              'Kadrlar eni ${n(plan.rollWidth)} mm'
              ' + qo‘shimcha ${n(plan.extraWidth)} mm',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          const Divider(height: 16),
          if (plan.rolls case final rolls? when !completed) ...[
            Text(rolls.label(n), style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
          ],
          if (readOnly) ...[
            AppInfoRow(
                label: 'Xomashyo turi', value: plan.material, labelWidth: 132),
            AppInfoRow(
                label: 'Qalinlik', value: '${plan.micron} µm', labelWidth: 132),
            AppInfoRow(
              label: 'Keng rulon metraji',
              value: '${n(plan.parentMetres)} m',
              labelWidth: 132,
            ),
          ] else ...[
            Text(
              '${plan.material} · ${plan.micron} µm · ${n(plan.parentMetres)} m',
              style: theme.textTheme.labelLarge,
            ),
            if (formula != null) ...[
              const Divider(height: 16),
              _CuttingJobFormulaTile(
                  formula: formula, padding: EdgeInsets.zero),
            ] else ...[
              const SizedBox(height: 8),
              const Text('Shnek formulasi biriktirilmagan.'),
            ],
          ],
        ],
      ),
    );
  }
}

class _CuttingJobFormulaTile extends StatelessWidget {
  const _CuttingJobFormulaTile({
    required this.formula,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final PreparationCuttingFormula formula;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ExpansionTile(
      key: const PageStorageKey('preparation-cutting-formula'),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: padding,
      childrenPadding: padding.add(const EdgeInsets.only(bottom: 14)),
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
    );
  }
}

List<PreparationCutGroup> preparationCutGroups(PreparationCuttingPlan plan) => [
  for (final order in plan.orders)
    (
      orderId: order.id,
      hadavoyIndex: null,
      label: order.code,
      title: order.title,
      count: order.lanes,
      width: order.width,
      metres: order.metres,
    ),
  for (final (index, variant) in plan.variants.indexed)
    if (variant.orderId == null)
      (
        orderId: null,
        hadavoyIndex: variant.hadavoy ? index : null,
        label: variant.hadavoy ? 'Hadavoy' : 'Variant ${index + 1}',
        title: variant.hadavoy && variant.metresPerLane < plan.parentMetres
            ? 'Astatka · ${preparationCuttingNumber(plan.parentMetres - variant.metresPerLane)} m' : '',
        count: variant.lanes,
        width: variant.width,
        metres: variant.lanes * variant.metresPerLane,
      ),
];

class _CuttingJobOrdersCard extends StatelessWidget {
  const _CuttingJobOrdersCard({
    required this.job,
    required this.readOnly,
    this.actions,
  });

  final PreparationCuttingJob job;
  PreparationCuttingPlan get plan => job.plan;
  final bool readOnly;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final n = preparationCuttingNumber;
    final overrun = plan.plannedOverrunMetres;
    final lengths = plan.individualLengths;
    final remaining = job.remainingParentMetres;
    final targets = [
      for (final order in plan.fullLengthOrders) order.label,
      for (final v in plan.variants)
        if (v.hadavoy && v.metresPerLane == plan.parentMetres)
          'Hadavoy ${preparationCuttingNumber(v.width)} mm',
    ].join(', ');
    final groups =
        readOnly ? const <PreparationCutGroup>[] : preparationCutGroups(plan);
    final lanes = groups.fold<int>(0, (sum, group) => sum + group.count);
    return _CuttingDetailCard(
      readOnly: readOnly,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (readOnly) ...[
            Text('Buyurtmalar', style: text.titleMedium),
            const SizedBox(height: 4),
            for (final (index, order) in plan.orders.indexed) ...[
              if (index > 0) const Divider(height: 12),
              PreparationCuttingOrderSummary(
                label: order.label,
                lanes: order.lanes,
                width: order.width,
                metres: order.metres,
                detailed: true,
                lengths: lengths[order.id],
              ),
            ],
          ] else ...[
            Text('Buyurtmalar (${plan.orders.length}) · $lanes ta kadr',
                style: text.titleMedium),
            const SizedBox(height: 8),
            PreparationCutStrip(groups, extra: plan.extraWidth, lengths: lengths,
                laneOrder: plan.laneOrder),
            const SizedBox(height: 8),
            PreparationCutTable(
              groups,
              lengths: lengths,
              compact: true,
              notes: (id) => [
                if (job.completion == null)
                  for (final variant in plan.variants)
                    if (variant.orderId == id)
                      PreparationOverrunNote(plan.laneDetails(variant, n) ??
                          _overrunLabel(variant, remaining)),
              ],
            ),
          ],
          if (!readOnly && job.completion == null && overrun > 0) ...[
            const Divider(height: 16),
            if (!plan.manualCut)
              Text('Rejadagi astatka · ${n(overrun)} m', style: text.titleSmall),
            if (remaining != null && remaining > 0 && targets.isNotEmpty)
              Text(
                '$targets uchun '
                '${job.detachedRolls.isEmpty ? 'jami' : 'yana'} ${n(remaining)} m aylantiring.',
                style: text.bodyMedium,
              ),
          ],
          if (readOnly && plan.variants.isNotEmpty) ...[
            const Divider(height: 16),
            Text('Variantlar', style: text.titleSmall),
            for (final (index, _) in plan.variants.indexed) _variantRow(context, index),
          ],
          if (actions case final actions?) ...[
            const Divider(height: 20),
            actions,
          ],
        ],
      ),
    );
  }

  String _overrunLabel(PreparationCuttingVariant variant, double? remaining) {
    final n = preparationCuttingNumber;
    final start = plan.parentMetres - variant.metresPerLane;
    final lanes = variant.lanes > 1 ? '${variant.lanes} × ' : '';
    if (remaining != null && remaining > 0 && remaining <= variant.metresPerLane) {
      return '${variant.lanePrefix}Qolgan $lanes${n(remaining)} m astatka bo‘ladi.';
    }
    return '${variant.lanePrefix}${n(start)} m dan keyin · $lanes${n(variant.metresPerLane)} m astatka';
  }

  Widget _variantRow(BuildContext context, int index) {
    final variant = plan.variants[index];
    final n = preparationCuttingNumber;
    final details = plan.laneDetails(variant, n);
    if (details != null) {
      final order = plan.orders.firstWhere((o) => o.id == variant.orderId);
      return PreparationOverrunNote(order.label, detail: details);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        '${variant.lanePrefix}${_variantLabel(plan, index)}'
        ' · ${n(variant.lanes)} × ${n(variant.metresPerLane)} m'
        '${variant.orderId == null ? '' : ' · ${n(plan.parentMetres - variant.metresPerLane)} m dan keyin astatka'}',
        style: variant.hadavoy
            ? TextStyle(color: Theme.of(context).hadavoyText, fontWeight: FontWeight.w600)
            : null,
      ),
    );
  }
}

String _variantLabel(PreparationCuttingPlan plan, int index) {
  final variant = plan.variants[index];
  if (variant.hadavoy) return 'Hadavoy · ${preparationCuttingNumber(variant.width)} mm';
  final label = variant.orderId == null
      ? ''
      : ' · ${plan.orders.firstWhere((order) => order.id == variant.orderId).label}';
  return 'Variant ${index + 1}$label · ${preparationCuttingNumber(variant.width)} mm';
}

String preparationCuttingRollTitle(
        PreparationCuttingPlan plan, PreparationCuttingRoll roll) =>
    switch ((roll.width, roll.orderId, roll.variantIndex)) {
      (final double width, final String id, _) =>
        '${plan.orders.firstWhere((order) => order.id == id).label} · ${preparationCuttingNumber(width)} mm',
      (final double width, _, _) =>
        'Keng rulon · ${preparationCuttingNumber(width)} mm',
      (_, final String orderId, _) =>
        plan.orders.firstWhere((order) => order.id == orderId).label,
      (_, _, final int variantIndex) => _variantLabel(plan, variantIndex),
      _ => 'Keng rulon',
    };

Iterable<Widget> preparationRemainderRows(PreparationCuttingJob job) sync* {
  final totals = job.orderRemainders;
  for (final order in job.plan.orders) {
    if (totals[order.id] case final metres?) {
      yield PreparationOverrunNote(
        '${order.label} · Astatka',
        detail: '${preparationCuttingNumber(metres)} m',
      );
    }
  }
}

Iterable<String> preparationRollTails(PreparationCuttingRoll roll) sync* {
  final n = preparationCuttingNumber;
  final tails = roll.laneTails;
  if (tails == null) {
    if (roll.orderId != null || roll.astatka > 0) {
      yield '${n(roll.astatka)} m';
    }
    return;
  }
  if (tails.isEmpty) yield '0 m';
  for (final tail in tails) {
    final lane = tail.count == 1
        ? '${(tail.index ?? 0) + 1}-kadr'
        : '${tail.count} ta kadrning har birida';
    final code = tail.code.isEmpty ? tail.orderId : tail.code;
    yield '$code · $lane · ${n(tail.metres)} m';
  }
}

Widget preparationCuttingRollRow(
  PreparationCuttingPlan plan,
  PreparationCuttingRoll roll,
) => ListTile(
  dense: true,
  contentPadding: EdgeInsets.zero,
  title: Text(preparationCuttingRollTitle(plan, roll)),
  subtitle: Text([
    preparationRollMeasurements(roll),
    if (plan.manualCut)
      for (final tail in preparationRollTails(roll)) 'Astatka · $tail',
  ].join('\n')),
);

String preparationRollMeasurements(PreparationCuttingRoll roll) => [
  '${preparationCuttingNumber(roll.metres)} m',
  if (roll.kg case final kg?) '${preparationCuttingNumber(kg)} kg',
].join(' · ');

enum _CuttingReport {
  remainder('Astatka topshirish', 'Topshirish'),
  detachRoll('Rulonni yechish', 'Yechishni saqlash'),
  complete('Ishni tugatish', 'Tugatish');

  const _CuttingReport(this.title, this.submitLabel);
  final String title, submitLabel;
}

class _CuttingReportSheet extends StatefulWidget {
  const _CuttingReportSheet({
    required this.job,
    required this.report,
    required this.warehouseName,
  });

  final PreparationCuttingJob job;
  final _CuttingReport report;
  final String? warehouseName;

  @override
  State<_CuttingReportSheet> createState() => _CuttingReportSheetState();
}

class _CuttingReportSheetState extends State<_CuttingReportSheet> {
  static final _quantityInput =
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));
  final _form = GlobalKey<FormState>();
  final _remainder = TextEditingController();
  final _note = TextEditingController();
  late final _roll =
      _CuttingRollInput(widget.job.plan.width, widget.job.nextParentMetres);
  PreparationCuttingOrder? _destination;
  late String _remainderOrder = widget.job.plan.orders.length == 1
      ? widget.job.plan.orders.single.id
      : '';
  bool get _hasRemainder => (_decimal(_remainder.text) ?? 0) > 0;
  String? _error;

  bool get _isComplete => widget.report == _CuttingReport.complete;
  bool get _isDetach => widget.report == _CuttingReport.detachRoll;
  bool get _showRoll =>
      (_isComplete || _isDetach) &&
      widget.job.plan.formula != null &&
      widget.job.rollDetached != true;

  @override
  void dispose() {
    _remainder.dispose();
    _note.dispose();
    _roll.dispose();
    super.dispose();
  }

  double? _decimal(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (_isComplete &&
        !_showRoll &&
        widget.job.detachedRolls.isEmpty &&
        _note.text.trim().isEmpty) {
      setState(() => _error = 'Ishni yopish sababini yozing.');
      return;
    }
    Navigator.of(context).pop(<String, Object?>{
      if (!_isDetach) 'remainder_m': _decimal(_remainder.text)!,
      if (!_isDetach && _hasRemainder) 'remainder_order_id': _remainderOrder,
      'note': _note.text.trim(),
      'rolls': [
        if (_showRoll)
          {
            if (_destination case final order?) 'order_id': order.id,
            'width_mm': _decimal(_roll.width.text)!,
            'metres': _decimal(_roll.metres.text)!,
            'kg': _decimal(_roll.kg.text)!,
          },
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      if (_showRoll) ...[
        const SizedBox(height: 12),
        Text('${widget.job.plan.material} · ${widget.job.plan.micron} µm'),
        const SizedBox(height: 8),
        PreparationCuttingOrderPicker(
          orders: widget.job.plan.orders,
          value: _destination?.id ?? '',
          unassignedLabel: 'Keng rulon',
          onChanged: (id) => setState(() {
            _destination =
                widget.job.plan.orders.where((o) => o.id == id).firstOrNull;
            _roll.width.text = _CuttingRollInput._format(
                _destination?.width ?? widget.job.plan.width);
            _roll.metres.clear();
          }),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _roll.width,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_quantityInput],
          decoration: InputDecoration(
              labelText: _destination == null
                  ? 'Keng rulon eni'
                  : 'Bichilgan rulon eni',
              suffixText: 'mm'),
          validator: (value) {
            final width = _decimal(value);
            if (_destination != null && width != _destination!.width) {
              return 'Eni buyurtmaga mos kelmadi';
            }
            return width != null && width.isFinite && width > 0
                ? null
                : 'Musbat en kiriting';
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _roll.metres,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_quantityInput],
          decoration: InputDecoration(
              labelText: 'Rulon metraji', suffixText: 'm',
              helperText: widget.job.plan.rollLimit == null ? null
                  : 'Bir rulon uchun ko‘pi bilan ${preparationCuttingNumber(widget.job.plan.rollLimit!)} m'),
          validator: (value) {
            final metres = _decimal(value);
            final limit = widget.job.plan.rollLimit;
            if (limit != null && metres != null && metres > limit) {
              return 'Maksimal metraj ${preparationCuttingNumber(limit)} m';
            }
            return metres != null && metres.isFinite && metres > 0
                ? null
                : 'Musbat metraj kiriting';
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _roll.kg,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_quantityInput],
          decoration: const InputDecoration(
              labelText: 'Sof og‘irlik', suffixText: 'kg'),
          validator: (value) {
            final kg = _decimal(value);
            return kg != null && kg.isFinite && kg >= 0.1
                ? null
                : 'Kamida 0.1 kg kiriting';
          },
        ),
        if (widget.warehouseName case final String warehouse)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Ombor · $warehouse'),
          ),
      ],
      if (!_isDetach)
        TextFormField(
          controller: _remainder,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_quantityInput],
          decoration: InputDecoration(
            labelText: _isComplete ? 'Yakuniy astatka' : 'Astatka',
            suffixText: 'm',
            helperText: widget.job.plan.plannedOverrunMetres > 0
                ? 'Rulondagi astatka avtomatik hisoblanadi. Faqat alohida topshirilgan metrajni kiriting.${_isComplete ? ' Bo‘lmasa 0 yozing.' : ''}'
                : _isComplete
                    ? 'Hozir topshiriladigan qoldiq. Qolmagan bo‘lsa 0 yozing.'
                    : null,
            helperMaxLines: 4,
          ),
          validator: (value) {
            final n = _decimal(value);
            return n != null && n.isFinite && (_isComplete ? n >= 0 : n > 0)
                ? null
                : 'Astatka metrajini kiriting';
          },
        ),
      if (!_isDetach && _hasRemainder) ...[
        const SizedBox(height: 8),
        PreparationCuttingOrderPicker(
          orders: widget.job.plan.orders,
          value: _remainderOrder,
          label: 'Astatka qaysi buyurtmaga?',
          unassignedLabel: 'Buyurtmani tanlang',
          validator: (id) => id == null || id.isEmpty
              ? 'Astatka buyurtmasini tanlang'
              : null,
          onChanged: (id) => setState(() => _remainderOrder = id ?? ''),
        ),
      ],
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
      WorkerOrderActionRow(
        first: WorkerSheetActionButton(
          style: workerOrderActionStyle,
          onPressed: () => Navigator.of(context).pop(),
          label: context.l10n.productionText('worker.action.cancel'),
        ),
        second: WorkerSheetActionButton(
          primary: true,
          style: workerOrderActionStyle,
          onPressed: _submit,
          label: widget.report.submitLabel,
        ),
      ),
    ];
    return Form(
      key: _form,
      child: WorkerOrderDetailList(
        respectKeyboard: true,
        children: [
          WorkerOrderDetailHeader(title: widget.report.title),
          WorkerOrderDetailCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fields,
            ),
          ),
        ],
      ),
    );
  }
}

class _CuttingRollInput {
  _CuttingRollInput(double plannedWidth, double? plannedMetres)
      : width = TextEditingController(text: _format(plannedWidth)),
        metres = TextEditingController(text: plannedMetres == null ? null : _format(plannedMetres));

  static String _format(double value) =>
      formatQuantity(value, decimalPlaces: 6, trimTrailingZeros: true);

  final TextEditingController width;
  final TextEditingController metres;
  final kg = TextEditingController();

  void dispose() {
    width.dispose();
    metres.dispose();
    kg.dispose();
  }
}
