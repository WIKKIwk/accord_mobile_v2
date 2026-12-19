import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/date_time_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/display/detail_info_row.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../../core/widgets/feedback/worker_corrections.dart';
import '../../shared/presentation/widgets/worker_output_history.dart';
import '../../shared/presentation/widgets/worker_wip_details_sheet.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_job_sheet.dart';
import 'widgets/preparation_cut_layout.dart';
import 'widgets/preparation_cutting_order_summary.dart';
import 'widgets/preparation_correction.dart';

Future<void> showPreparationCuttingHistory(
  BuildContext context,
  PreparationCuttingJob job, {
  required Future<void> Function() onChanged,
  required bool Function() isCurrent,
}) {
  final scope = currentSessionReadScope();
  final rolls = job.completion?.rolls ?? job.detachedRolls;
  final completion = job.completion;
  final identity = 'Bichim #${job.id} · ${cuttingJobTitle(job)}';
  final canReopen = completion != null &&
      job.status == 'completed' &&
      job.controlState == 'active';
  var busy = false;

  Future<void> openRoll(BuildContext sheet, PreparationCuttingRoll roll,
      {bool actions = false}) async {
    bool current() =>
        sheet.mounted && scope == currentSessionReadScope() && isCurrent();
    if (busy || !current()) return;
    Future<void> details() => _showRollQr(sheet, job, roll, current);
    busy = true;
    try {
      if (!actions || !canReopen) {
        await details();
        return;
      }
      final attempted = await previewWorkerReactivation(
        context: sheet,
        apparatus: 'preparation',
        orderId: job.id.toString(),
        batchId: job.revision.toString(),
        preparation: true,
        isCurrent: current,
        identityFor: (_) => [
          identity,
          preparationCuttingRollTitle(job.plan, roll),
          if (roll.barcode?.isNotEmpty == true) roll.barcode!,
        ].join('\n'),
        action: 'Ishni qayta ochish',
        explanation:
            'Bichim pauzada qayta ochiladi. Avval chiqarilgan rulonlar va hisobotlar saqlanadi.',
        detailsLabel: sheet.l10n
            .productionText('worker.reactivate.preparation_roll_details'),
        showDetails: details,
      );
      if (attempted && scope == currentSessionReadScope()) {
        if (sheet.mounted && ModalRoute.isCurrentOf(sheet) == true) {
          Navigator.of(sheet).pop();
        }
        await onChanged();
      }
    } finally {
      busy = false;
    }
  }

  final n = preparationCuttingNumber;
  final plan = job.plan;
  final note = completion?.note.trim() ?? '';
  final total = completion?.totalMetres ??
      rolls.fold<double>(0, (sum, roll) => sum + roll.metres);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) => scope != currentSessionReadScope()
          ? const SizedBox.shrink()
          : WorkerOutputHistory<PreparationCuttingRoll>(
              title: 'Rulonlar tarixi',
              subtitle: identity,
              items: rolls,
              newestFirst: true,
              compact: true,
              qrFor: rolls.any((roll) => roll.barcode?.isNotEmpty == true)
                  ? (roll) => roll.barcode ?? ''
                  : null,
              searchTitle: 'QR orqali rulon qidirish',
              manualLabel: 'Rulon QR kodini kiriting',
              notFoundLabel: 'Bu bichimda ushbu QR kodli rulon topilmadi.',
              summary: WorkerOutputSummary(
                title:
                    '${rolls.length} ta rulon · ${plan.orders.length} ta buyurtma',
                children: [
                  const SizedBox(height: 8),
                  if (job.completedAt case final time?)
                    DetailInfoRow(
                      label: 'Tugatilgan vaqt',
                      value: formatLocalDateTime(time),
                    ),
                  if (rolls.isEmpty)
                    const Text('Hali rulon yozilmagan.')
                  else
                    WorkerOutputTotalLine(
                      label: context.l10n
                          .productionText('worker.wip.history.total_meters'),
                      value: '${n(total)} m',
                    ),
                  WorkerOutputTotalLine(
                    label: 'Qayd etilgan astatka',
                    value: '${n(job.actualRemainder)} m',
                  ),
                  ...preparationRemainderRows(job),
                  if (rolls.isEmpty && canReopen)
                    PreparationCorrection(
                      apparatus: 'preparation',
                      workId: job.id.toString(),
                      occurrence: job.revision.toString(),
                      identity: identity,
                      onChanged: onChanged,
                    ),
                ],
              ),
              itemBuilder: (roll, index) => WorkerOutputCard(
                key: ValueKey('worker-wip-item-$index'),
                index: index,
                title: preparationCuttingRollTitle(plan, roll),
                onTap: () => openRoll(context, roll),
                onLongPress: () => openRoll(context, roll, actions: true),
                children: [
                  DetailInfoRow(
                    label: roll.kg == null ? 'Metraj' : 'Metraj · vazn',
                    value: preparationRollMeasurements(roll),
                    padding: EdgeInsets.zero,
                  ),
                  if (roll.orderId == null &&
                      roll.variantIndex == null &&
                      plan.orders.isNotEmpty)
                    DetailInfoRow(
                      label: 'Buyurtmalar',
                      value: plan.orders
                          .map((o) => o.code.isEmpty ? o.title : '№${o.code}')
                          .join(', '),
                      padding: const EdgeInsets.only(top: 6),
                    ),
                  if (roll.astatka > 0) ...[
                    if (roll.orderId != null && roll.astatka <= roll.metres)
                      DetailInfoRow(
                        label: 'Buyurtmaga',
                        value: '${n(roll.metres - roll.astatka)} m',
                        padding: const EdgeInsets.only(top: 6),
                      ),
                    PreparationOverrunNote('Astatka',
                        detail: '${n(roll.astatka)} m'),
                  ],
                ],
              ),
              footer: plan.orders.isEmpty && note.isEmpty
                  ? null
                  : _planCard(context, plan, note),
            ),
    ),
  );
}

Widget _planCard(
    BuildContext context, PreparationCuttingPlan plan, String note) {
  final theme = Theme.of(context);
  final caption = theme.textTheme.bodySmall
      ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
  return Card.filled(
    color: theme.colorScheme.surface,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plan.orders.isNotEmpty) ...[
            Text('Bichim rejasi', style: theme.textTheme.titleSmall),
            PreparationCutTable(
              preparationCutGroups(plan),
              compact: true,
              twoLine: true,
              notes: (id) => [
                for (final variant in plan.variants)
                  if (variant.orderId == id)
                    Text(
                        'Rejadagi astatka · ${preparationCuttingNumber(variant.metresPerLane * variant.lanes)} m',
                        style: caption),
              ],
            ),
          ],
          if (note.isNotEmpty) ...[
            if (plan.orders.isNotEmpty) const Divider(height: 16),
            Text(
                '${context.l10n.productionText('worker.wip.info.note')} · $note',
                style: caption),
          ],
        ],
      ),
    ),
  );
}

Future<void> _showRollQr(
  BuildContext context,
  PreparationCuttingJob job,
  PreparationCuttingRoll roll,
  bool Function() current,
) {
  final barcode = roll.barcode?.trim() ?? '';
  final n = preparationCuttingNumber;
  var qrOpen = true;
  bool canReprint() {
    final owner = AppSession.instance.profile?.ref;
    return qrOpen &&
        current() &&
        owner != null &&
        owner.isNotEmpty &&
        owner == job.workerId;
  }

  return showWorkerOutputQr(
    context: context,
    payload: barcode,
    bluetoothOnly: true,
    canReprint: canReprint,
    printLabel: (selection) async {
      final printer = selection.bluetoothPrinter;
      if (printer == null) throw const RpsQrReprintCancelled();
      final label = await MobileApi.instance.preparationCuttingRollLabel(
        job.id,
        barcode: barcode,
        printer: printer.printer,
        printMode: printer.printMode,
      );
      if (!canReprint()) throw const RpsQrReprintCancelled();
      if (label.epc.trim().toUpperCase() != barcode.toUpperCase()) {
        throw StateError('Yorliq tanlangan rulonga mos kelmadi.');
      }
      await printPreparationCuttingLabel(label, printer);
      return null;
    },
    builder: (onReprint) => ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) => !current()
          ? const SizedBox.shrink()
          : RpsQrReprintSheet(
              title: 'Rulon QR kodi',
              payload: barcode.toUpperCase(),
              itemName: preparationCuttingRollTitle(job.plan, roll),
              details: [
                RpsQrDetail('Material', job.plan.material),
                RpsQrDetail('Qalinligi', '${job.plan.micron} µm'),
                if (roll.width case final width?)
                  RpsQrDetail('Eni', '${n(width)} mm'),
                RpsQrDetail('Metraj', '${n(roll.metres)} m'),
                if (roll.kg case final kg?) RpsQrDetail('Vazni', '${n(kg)} kg'),
              ],
              reprintButtonKey: const ValueKey('preparation-cutting-reprint'),
              errorMessage: workerOutputPrintError,
              onReprint: onReprint,
            ),
    ),
  ).whenComplete(() => qrOpen = false);
}
