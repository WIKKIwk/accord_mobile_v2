import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/print_service.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/display/app_info_row.dart';
import '../../../core/widgets/feedback/worker_action_sheet.dart';
import '../../../core/widgets/feedback/worker_order_detail_sheet.dart';
import '../../../core/widgets/lists/lists.dart';
import '../../admin/presentation/progress_printer_picker.dart';
import '../../shared/models/app_models.dart' show UserRole;
import '../models/preparation_cutting_work.dart';
import '../models/preparation_models.dart';
import 'widgets/preparation_cutting_order_summary.dart';

String cuttingJobTitle(PreparationCuttingJob job) =>
    '${job.plan.material} · ${job.plan.micron} µm · ${preparationCuttingNumber(job.plan.width)} mm';

String preparationCuttingStatus(PreparationCuttingJob job) =>
    switch (job.status) {
      'pending' when job.plan.formula == null => 'Formula kerak',
      'in_progress' => 'Ishda',
      'paused' when job.rollDetached == true => 'Rulon yechilgan',
      'paused' => 'Pauzada',
      'completed' => 'Yopilgan',
      _ => 'Navbatda',
    };

String cuttingWorkError(Object error) => error is MobileApiException
    ? error.message
    : 'Ma’lumotni olib bo‘lmadi. Qayta urinib ko‘ring.';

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
    final profile = session.profile;
    if (!session.isLoggedIn ||
        profile?.role != UserRole.tayyorlovIshchisi ||
        job.completion != null) {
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
      resume => paused && hasFormula,
      detachRoll =>
        (running || paused) && hasFormula && job.rollDetached == false,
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
    if (job.status == 'paused' &&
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
    this.readOnly = false,
    this.onEdit,
    this.editLabel = 'Tahrirlash',
    this.initialAction,
  });

  final PreparationCuttingJob job;
  final bool canStart;
  final Future<void> Function() onChanged;
  final bool readOnly;
  final VoidCallback? onEdit;
  final String editLabel;
  final PreparationCuttingAction? initialAction;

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
  String? _printingBarcode;
  String? _error;
  Map<String, Object?>? _pendingCommand;

  bool get _current => mounted && _scope == currentSessionReadScope();
  bool get _actionsBlocked => _busy || _stale || _pendingCommand != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialAction case final action?) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => unawaited(_run(action)));
    }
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
            builder: (_) => _CuttingReportSheet(job: _job, report: report),
          );
    if (inputs == null) return null;
    final command = <String, Object?>{
      'action': action.command,
      'revision': _job.revision,
      ...inputs,
    };
    final requestId = sha256.convert(utf8.encode(jsonEncode(command)));
    return {...command, 'request_id': 'cut-$requestId'};
  }

  Future<void> _run([PreparationCuttingAction? action]) async {
    if (!_current || widget.readOnly || _busy || _stale) return;
    final pending = _pendingCommand;
    if (action == null && pending == null) return;
    if (action != null && pending != null) return;
    if (action != null &&
        !action.isAllowed(_job, isQueueHead: widget.canStart)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final command = pending ?? await _buildCommand(action!);
      if (!_current || command == null) return;
      _pendingCommand = command;
      final next =
          await MobileApi.instance.preparationCuttingAction(_job.id, command);
      if (!_current) return;
      setState(() {
        _pendingCommand = null;
        _job = next;
      });
      unawaited(widget.onChanged());
    } catch (error) {
      if (!_current) return;
      setState(() {
        final status = error is MobileApiException ? error.statusCode : null;
        if (status != null &&
            status >= 400 &&
            status < 500 &&
            !const {408, 425, 429}.contains(status)) {
          _pendingCommand = null;
        }
        _error = _pendingCommand == null
            ? cuttingWorkError(error)
            : 'Natija tasdiqlanmadi. Shu amalni qayta tekshiring.';
        _stale = const {401, 403, 404, 409}.contains(status);
      });
      if (_stale) unawaited(widget.onChanged());
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _printRoll(String barcode) async {
    if (!_current || _printingBarcode != null) return;
    setState(() => _printingBarcode = barcode);
    try {
      final printer = await pickProgressPrinter(context);
      if (!_current || printer == null) return;
      final label = await MobileApi.instance.preparationCuttingRollLabel(
        _job.id,
        barcode,
        printer: printer.printer,
        printMode: printer.printMode,
        driverUrl: printer.transport.isLocal ? null : printer.driverUrl,
      );
      if (!_current) return;
      if (!label.ok) throw StateError('Etiketka ma’lumoti olinmadi.');
      if (printer.transport.isLocal) {
        final result = await PrintService.printRps(
          label.toUsbPrintRequest(labelKind: 'material_product'),
          printerProfile: printer.offlinePrinter,
          bluetoothPrinter: printer.bluetoothPrinter,
          transport: printer.transport,
        );
        if (!result.ok) throw StateError('Printer chop etishni tasdiqlamadi.');
      }
      if (_current) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Etiketka chop etildi.')));
      }
    } catch (error) {
      if (_current) {
        final message = error is MobileApiException ? error.message : '';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message.isEmpty
              ? 'Rulon omborda saqlangan. Etiketkani qayta chop eting.'
              : message),
        ));
      }
    } finally {
      if (_current) setState(() => _printingBarcode = null);
    }
  }

  Widget _recordedRoll(PreparationCuttingRoll roll, bool owner) {
    final barcode = roll.barcode;
    return _cuttingRollRow(
      _job.plan,
      roll,
      trailing: !widget.readOnly && owner && barcode != null
          ? IconButton(
              tooltip: 'Etiketka chop etish',
              icon: const Icon(Icons.print_outlined),
              onPressed:
                  _printingBarcode == null ? () => _printRoll(barcode) : null,
            )
          : null,
    );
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
                : const _CuttingWorkerSheetHeader(title: '');
          }
          final plan = _job.plan;
          final theme = Theme.of(context);
          final n = preparationCuttingNumber;
          final completion = _job.completion;
          final formula = plan.formula;
          final owner = _job.workerId == AppSession.instance.profile?.ref;
          final firstAction = switch (_job.status) {
            'pending' => PreparationCuttingAction.start,
            'in_progress' => PreparationCuttingAction.detachRoll,
            'paused' => PreparationCuttingAction.resume,
            _ => null,
          };
          final canUseFirst = firstAction?.isAllowed(
                _job,
                isQueueHead: widget.canStart,
              ) ==
              true;
          final canFinish = PreparationCuttingAction.complete.isAllowed(_job);
          final showActions = !widget.readOnly &&
              completion == null &&
              (canUseFirst || canFinish || _error != null);
          final gap = SizedBox(height: widget.readOnly ? 8 : 4);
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
                        label: Text(widget.editLabel),
                        onPressed: widget.onEdit,
                      ),
              ),
              const SizedBox(height: 8),
            ],
            _CuttingJobSetupCard(plan: plan, readOnly: widget.readOnly),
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
              plan: plan,
              readOnly: widget.readOnly,
              actions: showActions
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error case final error?) ...[
                          Text(error,
                              style: TextStyle(color: theme.colorScheme.error)),
                          if (_pendingCommand != null)
                            TextButton(
                              onPressed: _busy ? null : () => _run(),
                              child: const Text('Qayta tekshirish'),
                            ),
                          if (canUseFirst || canFinish)
                            const SizedBox(height: 8),
                        ],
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
              for (final roll in completion.rolls) _recordedRoll(roll, owner),
              Text(
                  'Jami astatka: ${n(_job.reportedRemainder + completion.remainder)} m'),
              if (completion.note.isNotEmpty) Text(completion.note),
            ] else ...[
              if (_job.detachedRolls.isNotEmpty) ...[
                Text('Yechilgan rulonlar', style: theme.textTheme.titleMedium),
                for (final roll in _job.detachedRolls)
                  _recordedRoll(roll, owner),
                const SizedBox(height: 8),
              ],
              if (formula == null && widget.readOnly)
                const Text('Shnek formulasi biriktirilmagan.')
              else if (formula != null &&
                  !widget.readOnly &&
                  _job.status == 'pending' &&
                  !widget.canStart)
                const Text('Navbat boshidagi bichim tugagach boshlash mumkin.'),
              if (_job.reportedRemainder > 0)
                Text('Topshirilgan astatka: ${n(_job.reportedRemainder)} m'),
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
                  _CuttingWorkerSheetHeader(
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

class _CuttingWorkerSheetHeader extends StatelessWidget {
  const _CuttingWorkerSheetHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 14, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null)
                  Text(subtitle!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      )),
                Text(title,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          WorkerOrderDetailCloseButton(
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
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
  const _CuttingJobSetupCard({required this.plan, required this.readOnly});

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
              'Kadrlar eni ${n(plan.width - plan.extraWidth)} mm'
              ' + qo‘shimcha ${n(plan.extraWidth)} mm',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          const Divider(height: 16),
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

class _CuttingJobOrdersCard extends StatelessWidget {
  const _CuttingJobOrdersCard({
    required this.plan,
    required this.readOnly,
    this.actions,
  });

  final PreparationCuttingPlan plan;
  final bool readOnly;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final n = preparationCuttingNumber;
    final standaloneVariants = plan.variants.indexed
        .where((entry) => readOnly || entry.$2.orderId == null);
    return _CuttingDetailCard(
      readOnly: readOnly,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            readOnly ? 'Buyurtmalar' : 'Buyurtmalar (${plan.orders.length})',
            style: text.titleMedium,
          ),
          const SizedBox(height: 4),
          for (final (index, order) in plan.orders.indexed) ...[
            if (index > 0) const Divider(height: 12),
            if (readOnly)
              PreparationCuttingOrderSummary(
                label: order.label,
                lanes: order.lanes,
                width: order.width,
                metres: order.metres,
                detailed: true,
              )
            else ...[
              ExpansionTile(
                key: PageStorageKey(order.id),
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: PreparationCuttingOrderSummary(
                  label: order.label,
                  lanes: order.lanes,
                  width: order.width,
                  metres: order.metres,
                  showTotal: false,
                ),
                children: [
                  Text('Jami metraj · ${n(order.metres)} m',
                      style: text.bodySmall),
                ],
              ),
              for (final (variantIndex, variant) in plan.variants.indexed)
                if (variant.orderId == order.id)
                  _variantRow(variantIndex, showOrder: false),
            ],
          ],
          if (standaloneVariants.isNotEmpty) ...[
            const Divider(height: 16),
            Text('Variantlar', style: text.titleSmall),
            for (final (index, _) in standaloneVariants) _variantRow(index),
          ],
          if (actions case final actions?) ...[
            const Divider(height: 20),
            actions,
          ],
        ],
      ),
    );
  }

  Widget _variantRow(int index, {bool showOrder = true}) {
    final variant = plan.variants[index];
    final n = preparationCuttingNumber;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        '${_variantLabel(plan, index, showOrder: showOrder)}'
        ' · ${n(variant.lanes)} × ${n(variant.metresPerLane)} m'
        '${variant.orderId == null ? '' : ' · ${n(plan.parentMetres - variant.metresPerLane)} m da bobinani almashtiring'}',
      ),
    );
  }
}

String _variantLabel(PreparationCuttingPlan plan, int index,
    {bool showOrder = true}) {
  final variant = plan.variants[index];
  final label = !showOrder || variant.orderId == null
      ? ''
      : ' · ${plan.orders.firstWhere((order) => order.id == variant.orderId).label}';
  return 'Variant ${index + 1}$label · ${preparationCuttingNumber(variant.width)} mm';
}

Widget _cuttingRollRow(PreparationCuttingPlan plan, PreparationCuttingRoll roll,
    {Widget? trailing}) {
  final metres = '${preparationCuttingNumber(roll.metres)} m';
  final kg = roll.kg;
  final quantity =
      kg == null ? metres : '$metres · ${preparationCuttingNumber(kg)} kg';
  return ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(roll.orderId != null
        ? plan.orders.firstWhere((order) => order.id == roll.orderId).label
        : _variantLabel(plan, roll.variantIndex!)),
    subtitle: trailing == null ? null : Text(quantity),
    trailing: trailing ?? Text(quantity),
  );
}

enum _CuttingReport {
  remainder('Astatka topshirish', 'Topshirish'),
  detachRoll('Rulonni yechish', 'Yechishni saqlash'),
  complete('Ishni tugatish', 'Tugatish');

  const _CuttingReport(this.title, this.submitLabel);
  final String title, submitLabel;
}

class _CuttingReportSheet extends StatefulWidget {
  const _CuttingReportSheet({required this.job, required this.report});

  final PreparationCuttingJob job;
  final _CuttingReport report;

  @override
  State<_CuttingReportSheet> createState() => _CuttingReportSheetState();
}

class _CuttingReportSheetState extends State<_CuttingReportSheet> {
  final _form = GlobalKey<FormState>();
  final _remainder = TextEditingController();
  final _note = TextEditingController();
  final _rolls = <_CuttingRollInput>[];
  late final _outputs = [
    for (final order in widget.job.plan.orders)
      (
        label: order.label,
        orderId: order.id,
        variantIndex: null as int?,
        width: order.width,
        metres: order.metres / order.lanes,
      ),
    for (final (index, _) in widget.job.plan.variants.indexed)
      (
        label: _variantLabel(widget.job.plan, index),
        orderId: null as String?,
        variantIndex: index,
        width: widget.job.plan.variants[index].width,
        metres: widget.job.plan.variants[index].metresPerLane,
      ),
  ];
  String? _error;

  bool get _isComplete => widget.report == _CuttingReport.complete;
  bool get _isDetach => widget.report == _CuttingReport.detachRoll;
  bool get _canAddRolls =>
      (_isComplete || _isDetach) &&
      widget.job.plan.formula != null &&
      widget.job.rollDetached != true &&
      _outputs.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_isDetach && _canAddRolls) _addRoll();
  }

  void _addRoll() {
    final selection = _rolls.length % _outputs.length;
    _rolls.add(_CuttingRollInput(selection, _outputs[selection].metres));
  }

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
    if (_isDetach && _rolls.isEmpty) {
      setState(() => _error = 'Yechilgan rulonni qo‘shing.');
      return;
    }
    if (_isComplete &&
        _rolls.isEmpty &&
        widget.job.detachedRolls.isEmpty &&
        _note.text.trim().isEmpty) {
      setState(() => _error = _canAddRolls
          ? 'Rulon qo‘shing yoki rulon chiqmaganini izohlang.'
          : 'Ishni yopish sababini yozing.');
      return;
    }
    Navigator.of(context).pop(<String, Object?>{
      if (!_isDetach) 'remainder_m': _decimal(_remainder.text)!,
      'note': _note.text.trim(),
      'rolls': [
        for (final roll in _rolls)
          {
            if (_outputs[roll.selection].orderId case final id?) 'order_id': id,
            if (_outputs[roll.selection].variantIndex case final i?)
              'variant_index': i,
            'metres': _decimal(roll.metres.text)!,
            'kg': _decimal(roll.kg.text)!,
          },
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      if (_isComplete && widget.job.detachedRolls.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Avval yechilgan rulonlar',
            style: Theme.of(context).textTheme.titleMedium),
        for (final roll in widget.job.detachedRolls)
          _cuttingRollRow(widget.job.plan, roll),
        const SizedBox(height: 8),
      ],
      if (_canAddRolls) ...[
        const SizedBox(height: 12),
        for (final (index, roll) in _rolls.indexed)
          Padding(
            key: ObjectKey(roll),
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(children: [
              DropdownButtonFormField<int>(
                initialValue: roll.selection,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Buyurtma yoki variant'),
                items: [
                  for (final (i, output) in _outputs.indexed)
                    DropdownMenuItem(
                        value: i,
                        child: Text(output.label,
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) {
                  if (value == null || value == roll.selection) return;
                  setState(() {
                    roll.selection = value;
                    roll.metres.text =
                        _CuttingRollInput.formatMetres(_outputs[value].metres);
                  });
                },
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '${widget.job.plan.material} · '
                    '${preparationCuttingNumber(_outputs[roll.selection].width)} mm · '
                    '${widget.job.plan.micron} µm',
                  ),
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: TextFormField(
                  controller: roll.metres,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Rulon metraji', suffixText: 'm'),
                  validator: (value) {
                    final n = _decimal(value);
                    return n != null && n.isFinite && n > 0
                        ? null
                        : 'Musbat metraj kiriting';
                  },
                )),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: roll.kg,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Sof og‘irlik', suffixText: 'kg'),
                    validator: (value) {
                      final kg = _decimal(value);
                      return kg != null && kg.isFinite && kg >= 0.1
                          ? null
                          : 'Kamida 0.1 kg kiriting';
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'Rulonni olib tashlash',
                  onPressed: () {
                    setState(() {
                      _rolls.removeAt(index);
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
            onPressed: _rolls.length >= 500 ? null : () => setState(_addRoll),
            icon: const Icon(Icons.add),
            label: const Text('Rulon qo‘shish'),
          ),
        ),
      ],
      if (widget.job.plan.warehouse case final String warehouse
          when _canAddRolls)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Ombor · $warehouse'),
        ),
      if (!_isDetach)
        TextFormField(
          controller: _remainder,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _isComplete ? 'Yakuniy astatka' : 'Astatka',
            suffixText: 'm',
            helperText: _isComplete
                ? 'Hozir topshiriladigan qoldiq. Qolmagan bo‘lsa 0 yozing.'
                : null,
            helperMaxLines: 2,
          ),
          validator: (value) {
            final n = _decimal(value);
            return n != null && n.isFinite && (_isComplete ? n >= 0 : n > 0)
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
          _CuttingWorkerSheetHeader(title: widget.report.title),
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
  _CuttingRollInput(this.selection, double plannedMetres)
      : metres = TextEditingController(text: formatMetres(plannedMetres));

  static String formatMetres(double value) =>
      formatQuantity(value, decimalPlaces: 6, trimTrailingZeros: true);

  int selection;
  final TextEditingController metres;
  final kg = TextEditingController();

  void dispose() {
    metres.dispose();
    kg.dispose();
  }
}
