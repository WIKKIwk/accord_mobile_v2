import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/transfer/transfer_list.dart';
import '../../../core/widgets/transfer/work_map_apparatus_picker.dart';
import '../../../core/widgets/transfer/work_map_transfer_page.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_job_sheet.dart';
import 'widgets/preparation_cutting_order_summary.dart';

enum _PreparationMoveQueue { team }

typedef _RollDrag
    = TransferDragPayload<PreparationCuttingJob, _PreparationMoveQueue>;

class PreparationRollMoveView extends StatelessWidget {
  const PreparationRollMoveView({super.key, required this.rolls});

  final List<PreparationCuttingJob> rolls;

  @override
  Widget build(BuildContext context) => WorkMapTransferPage<
          PreparationCuttingJob, _PreparationMoveQueue, _RollDrag>(
        top: _PreparationMoveQueue.team,
        bottom: null,
        topItems: rolls,
        bottomItems: const [],
        zoneTitle: (queue) => 'Jamoa navbati',
        emptyMessage: (queue) => 'Ko‘chirish uchun rulon topilmadi.',
        onPickBottom: () => showWorkMapApparatusPicker<String>(
          context: context,
          options: const [],
          optionTitle: (name) => name,
          emptyMessage: 'Ko‘chirish uchun boshqa apparat yo‘q',
        ),
        selectedItemIds: const {},
        draggingItems: const [],
        draggingSource: null,
        canMoveTo: (roll, target, source) => false,
        isItemDisabled: (roll, queue) => !roll.canReorder,
        sameZone: (first, second) => first == second,
        itemId: (roll) => '${roll.id}',
        itemKey: (roll, queue, disabled) =>
            ValueKey('preparation-roll-move-source-${roll.id}'),
        batchLabel: (count) => '$count ta rulon',
        onToggleSelect: (id) {},
        buildDragPayload: (
                {required item, required source, required zoneItems}) =>
            _RollDrag(items: [item], source: source),
        onDragStarted: (payload) {},
        onDragEnded: () {},
        onMove: ({required items, required from, required to}) async {},
        itemCardBuilder: ({
          required item,
          required index,
          required slot,
          required selected,
          required disabled,
          required onToggleSelect,
          required trailing,
          required borderRadiusOverride,
        }) {
          final identity = 'preparation-roll-move-${item.id}';
          final theme = Theme.of(context);
          return TransferListRow(
            slot: slot,
            title: TransferItemTitle(
              code: '',
              title: 'Rulon #${item.id}',
              identity: identity,
              theme: theme,
              scheme: theme.colorScheme,
            ),
            subtitle:
                '${cuttingJobTitle(item)} · ${preparationCuttingNumber(item.plan.parentMetres)} m',
            identity: identity,
            leading: TransferIndexBadge(index: index, selected: selected),
            trailing: onToggleSelect != null && trailing != null
                ? trailing
                : const SizedBox.shrink(),
            onTap: onToggleSelect,
            borderRadiusOverride: borderRadiusOverride,
          );
        },
      );
}
