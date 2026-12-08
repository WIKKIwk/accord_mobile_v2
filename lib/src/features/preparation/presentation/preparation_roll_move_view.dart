import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/transfer/transfer_list.dart';
import '../../../core/widgets/transfer/two_pane_transfer.dart';
import '../models/preparation_cutting_work.dart';
import 'preparation_cutting_job_sheet.dart';
import 'widgets/preparation_cutting_order_summary.dart';

typedef _RollMoveZone = ({bool source, int? beforeId});
const _RollMoveZone _source = (source: true, beforeId: null);

class _RollDrag
    extends TransferDragPayload<PreparationCuttingJob, _RollMoveZone> {
  _RollDrag(PreparationCuttingJob roll, _RollMoveZone zone, this.version)
      : super(items: [roll], source: zone);

  final String version;
}

class PreparationRollMoveView extends StatefulWidget {
  const PreparationRollMoveView({
    super.key,
    required this.rolls,
    required this.destinations,
    required this.version,
    required this.moving,
    required this.onDragChanged,
    required this.onMove,
  });

  final List<PreparationCuttingJob> rolls;
  final List<PreparationCuttingJob> destinations;
  final String version;
  final bool moving;
  final ValueChanged<bool> onDragChanged;
  final Future<void> Function(int jobId, int? beforeId, String version) onMove;

  @override
  State<PreparationRollMoveView> createState() =>
      _PreparationRollMoveViewState();
}

class _PreparationRollMoveViewState extends State<PreparationRollMoveView> {
  int? _selected;
  _RollDrag? _drag;

  bool get _enabled => !widget.moving && widget.destinations.length > 1;

  bool _canDrop(PreparationCuttingJob item, _RollMoveZone target,
          _RollMoveZone source) =>
      _enabled && source.source && !target.source && item.id != target.beforeId;

  @override
  Widget build(BuildContext context) {
    final destinations = widget.destinations;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: TwoPaneTransfer(
        topHeader: const TransferPickerHeader(
          title: 'Jamoa navbati',
          icon: Icons.format_list_numbered_rounded,
          onTap: null,
        ),
        topBody: _zone(
          _source,
          items: widget.rolls,
          empty: const Center(child: Text('Ko‘chirish uchun rulon topilmadi.')),
        ),
        bottomHeader: const TransferPickerHeader(
          title: 'Joylashtirish',
          icon: Icons.move_down_rounded,
          onTap: null,
        ),
        bottomBody: destinations.length < 2
            ? const Center(
                child: Text('Tartiblash uchun kamida ikkita rulon kerak.'))
            : ListView.separated(
                key: const PageStorageKey('preparation-roll-move-destinations'),
                itemCount: destinations.length + 1,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: M3SegmentedListGeometry.gap),
                itemBuilder: (context, index) {
                  final before =
                      index < destinations.length ? destinations[index] : null;
                  final zone = (source: false, beforeId: before?.id);
                  return _zone(
                    zone,
                    empty: TransferListRow(
                      key: ValueKey(
                          'preparation-roll-move-before-${before?.id ?? 'end'}'),
                      identity:
                          'preparation-roll-target-${before?.id ?? 'end'}',
                      slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
                        index,
                        destinations.length + 1,
                      ),
                      title: Text(before == null
                          ? 'Navbat oxiriga'
                          : 'Rulon #${before.id} dan oldinga'),
                      subtitle: before == null ? '' : cuttingJobTitle(before),
                      leading: TransferIndexBadge(index: index),
                      trailing: const Icon(Icons.arrow_downward_rounded),
                      onTap: widget.rolls.any((roll) =>
                              roll.id == _selected &&
                              _canDrop(roll, zone, _source))
                          ? () => unawaited(widget.onMove(
                              _selected!, zone.beforeId, widget.version))
                          : null,
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _zone(
    _RollMoveZone zone, {
    List<PreparationCuttingJob> items = const [],
    required Widget empty,
  }) =>
      TransferDropZone<PreparationCuttingJob, _RollMoveZone, _RollDrag>(
        zone: zone,
        items: items,
        selectedItemIds: {if (_selected case final selected?) '$selected'},
        draggingItems: _drag?.items ?? const [],
        draggingSource: _drag?.source,
        canMoveTo: _canDrop,
        isItemDisabled: (roll, zone) => !_enabled,
        sameZone: (a, b) => a == b,
        itemId: (roll) => '${roll.id}',
        itemKey: (roll, zone, disabled) =>
            ValueKey('preparation-roll-move-source-${roll.id}'),
        emptyState: empty,
        batchLabel: (count) => '$count ta rulon',
        onToggleSelect: (id) {
          final rollId = int.parse(id);
          setState(() => _selected = _selected == rollId ? null : rollId);
        },
        buildDragPayload: (
                {required item, required source, required zoneItems}) =>
            _RollDrag(item, source, widget.version),
        onDragStarted: (payload) {
          setState(() => _drag = payload);
          widget.onDragChanged(true);
        },
        onDragEnded: () {
          if (!mounted || _drag == null) return;
          setState(() => _drag = null);
          widget.onDragChanged(false);
        },
        onMove: ({required items, required from, required to}) => widget.onMove(
            items.single.id, to.beforeId, _drag?.version ?? widget.version),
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
            leading: TransferIndexBadge(
                index: index, selected: selected, onTap: onToggleSelect),
            trailing: trailing ??
                TransferDragHandle(color: theme.colorScheme.onSurfaceVariant),
            onTap: onToggleSelect,
            borderRadiusOverride: borderRadiusOverride,
            disabled: disabled,
          );
        },
      );
}
