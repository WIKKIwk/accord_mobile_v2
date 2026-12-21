import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/transfer/transfer_list.dart';
import '../../../production/presentation/widgets/production_sequence_row.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';
import '../../models/preparation_cutting_work.dart';
import '../preparation_cutting_job_sheet.dart';
import 'preparation_cutting_order_summary.dart';

String preparationCuttingWorkMapSubtitle(PreparationCuttingJob job) {
  final completion = job.completion;
  if (completion != null) {
    return '${completion.rolls.length} ta rulon · ${preparationCuttingNumber(completion.totalMetres)} m';
  }
  return '${preparationCuttingNumber(job.plan.parentMetres)} m · ${job.plan.orders.length} ta buyurtma';
}

String? preparationCuttingWorkMapStatusLabel(PreparationCuttingJob job) {
  if (job.controlState == 'active' &&
      ((job.status == 'pending' && job.plan.formula != null) ||
          job.status == 'completed')) {
    return null;
  }
  return preparationCuttingStatus(job);
}

Color? _cuttingJobAccent(PreparationCuttingJob job, {required bool history}) {
  if (history) {
    return job.status == 'completed'
        ? productionSequenceInProgressAccent
        : productionSequencePausedAccent;
  }
  return switch (job.controlState) {
    'frozen' => productionSequenceFrozenAccent,
    'freeze_requested' ||
    'early_close_requested' =>
      productionSequencePausedAccent,
    _ => switch (job.status) {
        'in_progress' => productionSequenceInProgressAccent,
        'paused' => productionSequencePausedAccent,
        _ => null,
      },
  };
}

class PreparationCuttingJobRow extends StatelessWidget {
  const PreparationCuttingJobRow({
    super.key,
    required this.job,
    required this.identity,
    required this.index,
    required this.slot,
    required this.subtitle,
    this.history = false,
    this.statusLabel,
    this.dragHandle,
    this.onTap,
    this.onLongPress,
    this.showActions = false,
  });

  final PreparationCuttingJob job;
  final String identity;
  final int index;
  final M3SegmentVerticalSlot slot;
  final String subtitle;
  final bool history;
  final String? statusLabel;
  final Widget? dragHandle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _cuttingJobAccent(job, history: history);
    return ProductionSequenceRow(
      slot: slot,
      identity: identity,
      index: index,
      cover: OrderCoverImage(
        displayName: job.plan.material,
        heroTag: identity,
      ),
      title: TransferItemTitle(
        code: '',
        title: cuttingJobTitle(job),
        identity: identity,
        theme: theme,
        scheme: theme.colorScheme,
        titleFontWeight: FontWeight.w500,
      ),
      subtitle: subtitle,
      statusLabel: statusLabel,
      backgroundColor:
          accent == null ? null : productionSequenceTint(context, accent),
      dragHandle: dragHandle,
      trailing: showActions && onLongPress != null
          ? IconButton(
              tooltip: 'Rulon amallari',
              icon: const Icon(Icons.more_vert),
              onPressed: onLongPress,
            )
          : null,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
