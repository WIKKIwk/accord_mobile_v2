import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/session/state/app_session.dart';
import '../../../core/widgets/feedback/rps_qr_reprint_sheet.dart';
import '../../shared/presentation/progress_printer_picker.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_job_sheet.dart';
import 'widgets/preparation_cutting_order_summary.dart';
import 'widgets/preparation_correction.dart';

Future<void> showPreparationCuttingHistory(
  BuildContext context,
  PreparationCuttingJob job, {Future<void> Function()? onChanged}
) {
  final scope = currentSessionReadScope();
  final rolls = job.completion?.rolls ?? job.detachedRolls;
  final completion = job.completion;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) => scope != currentSessionReadScope()
          ? const SizedBox.shrink()
          : SafeArea(
              top: false,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  Text('Rulonlar tarixi',
                      style: Theme.of(context).textTheme.titleLarge),
                  Text('Bichim #${job.id} · ${cuttingJobTitle(job)}'),
                  const SizedBox(height: 12),
                  if (rolls.isEmpty) const Text('Hali rulon yozilmagan.'),
                  for (final roll in rolls)
                    preparationCuttingRollRow(
                      job.plan,
                      roll,
                      onTap: roll.barcode?.trim().isNotEmpty == true
                          ? () => _showRollQr(context, job, roll, scope)
                          : null,
                    ),
                  if (completion != null)
                    Text('Jami astatka: ${preparationCuttingNumber(job.actualRemainder)} m'),
                  ...preparationRemainderRows(job),
                  if (completion != null) ...[
                    if (completion.note.isNotEmpty) Text(completion.note),
                    if (job.controlState == 'active' && onChanged != null)
                      PreparationCorrection(
                        apparatus: 'preparation', workId: job.id.toString(),
                        occurrence: job.revision.toString(),
                        identity: 'Bichim #${job.id} · ${cuttingJobTitle(job)}',
                        onChanged: onChanged,
                      ),
                  ],
                ],
              ),
            ),
    ),
  );
}

Future<void> _showRollQr(
  BuildContext context,
  PreparationCuttingJob job,
  PreparationCuttingRoll roll,
  String scope,
) {
  final barcode = roll.barcode!.trim();
  final owner = AppSession.instance.profile?.ref;
  final canReprint = owner != null && owner.isNotEmpty && owner == job.workerId;
  final n = preparationCuttingNumber;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => ListenableBuilder(
      listenable: AppSession.instance.revision,
      builder: (context, _) => scope != currentSessionReadScope()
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
              errorMessage: (error) => error is MobileApiException
                  ? error.message
                  : 'Etiketka chop etilmadi. Qayta urinib ko‘ring.',
              onReprint: canReprint
                  ? () => _reprint(context, job.id, barcode, scope)
                  : null,
            ),
    ),
  );
}

Future<String?> _reprint(
  BuildContext context,
  int jobId,
  String barcode,
  String scope,
) async {
  final printer = (await pickProgressPrinter(context, bluetoothOnly: true))
      ?.bluetoothPrinter;
  if (printer == null ||
      !context.mounted ||
      scope != currentSessionReadScope()) {
    throw const RpsQrReprintCancelled();
  }
  final label = await MobileApi.instance.preparationCuttingRollLabel(
    jobId,
    barcode: barcode,
    printer: printer.printer,
    printMode: printer.printMode,
  );
  if (!context.mounted || scope != currentSessionReadScope()) {
    throw const RpsQrReprintCancelled();
  }
  await printPreparationCuttingLabel(label, printer);
  return null;
}
