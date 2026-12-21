import 'dart:math' show cos, sin;

import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/transfer/transfer_list.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart'
    show kOrderCoverWidth;
import '../../logic/apparatus_queue_state.dart';
import '../../logic/canonical_apparatus_display.dart';
import '../../logic/order_card_tone.dart';
import '../../logic/order_identity.dart';
import '../../logic/production_map_chain.dart';
import '../../models/production_map_models.dart';
import 'order_card_colors.dart';
import 'order_document_number_label.dart';
import 'order_titles.dart';
import 'pending_order_widgets.dart';
import 'production_order_cover_image.dart';

part 'order_watermarks.dart';

class OpenedOrderList extends StatelessWidget {
  const OpenedOrderList({
    super.key,
    this.asSliver = false,
    this.rowGap = 4,
    this.pendingOrders = const [],
    this.orderRows = const {},
    this.pendingRows = const [],
    this.onPendingRow,
    this.onPendingOrder,
    required this.orders,
    required this.apparatusCatalog,
    required this.customerNameByMapId,
    required this.orderStatusesByOrderId,
    required this.orderControlsByOrderId,
    required this.queueStatesByApparatus,
    required this.stageStatesByOrderId,
    required this.queueActionControlsByApparatus,
    required this.visibleOrderIdsByApparatus,
    this.selectedOrderId = '',
    this.selectedOrderIds = const {},
    this.onLongPressPendingRow,
    required this.onInfoOrder,
    required this.onLongPressOrder,
  });
  final List<PendingOrder> pendingOrders;
  final Map<String, AdminOrderListRow> orderRows;
  final List<AdminPendingOrderListRow> pendingRows;
  final ValueChanged<AdminPendingOrderListRow>? onPendingRow;
  final bool asSliver;
  final double rowGap;
  final ValueChanged<PendingOrder>? onPendingOrder;
  final List<ProductionMapSaved> orders;
  final List<AdminApparatus> apparatusCatalog;
  final Map<String, String> customerNameByMapId;
  final Map<String, AdminProductionOrderStatusDetail> orderStatusesByOrderId;
  final Map<String, AdminOrderControlState> orderControlsByOrderId;
  final Map<String, Map<String, String>> queueStatesByApparatus;
  final Map<String, Map<String, String>> stageStatesByOrderId;
  final Map<String, Map<String, AdminApparatusQueueOrderActionControl>>
      queueActionControlsByApparatus;
  final Map<String, List<String>> visibleOrderIdsByApparatus;
  final String selectedOrderId;
  final Set<String> selectedOrderIds;
  final ValueChanged<AdminPendingOrderListRow>? onLongPressPendingRow;
  final ValueChanged<ProductionMapSaved>? onInfoOrder;
  final ValueChanged<ProductionMapSaved> onLongPressOrder;

  @override
  Widget build(BuildContext context) {
    final pendingCount = pendingOrders.length + pendingRows.length;
    final totalCount = pendingCount + orders.length;
    final orderActivityStates = queueActivityStatesForOrders(
      orderIds: orders.map((order) => order.map.id),
      queueStatesByApparatus: queueStatesByApparatus,
      visibleOrderIdsByApparatus: visibleOrderIdsByApparatus,
    );
    final l10n = context.l10n;
    Widget buildChild(int rowIndex) {
      if (rowIndex < pendingRows.length) {
        final pending = pendingRows[rowIndex];
        return PendingOrderSummaryCard(
          key: ValueKey('pending-order-${pending.id}'),
          row: pending,
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
              rowIndex, totalCount),
          selected: selectedOrderIds.contains(pending.id),
          onLongPress: onLongPressPendingRow == null
              ? null
              : () => onLongPressPendingRow!(pending),
          onTap: () => onPendingRow?.call(pending),
        );
      }
      if (rowIndex < pendingCount) {
        final pending = pendingOrders[rowIndex - pendingRows.length];
        return PendingOrderCard(
          key: ValueKey('pending-order-${pending.id}'),
          order: pending,
          slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
            rowIndex,
            totalCount,
          ),
          onTap: () => onPendingOrder?.call(pending),
        );
      }
      final index = rowIndex - pendingCount;
      final order = orders[index];
      final orderId = order.map.id.trim();
      final summary = orderRows[orderId];
      final tone = summary != null
          ? sequenceOrderCardTone(summary.displayState)
          : resolveOrderCardTone(
              printPreflightPassed: orderPrintPreflightPassed(
                orderId: orderId,
                queueStates: queueStatesByApparatus,
                controls: queueActionControlsByApparatus,
              ),
              orderStatus: orderStatusesByOrderId[orderId],
              orderControl: adminProductionMapOrderControlFor(
                orderControlsByOrderId,
                orderId,
              ),
              orderActivityState: orderActivityStates[orderId],
            );
      return _OpenedOrderRow(
        key: ValueKey('opened-order-$orderId'),
        slot: M3SegmentedListGeometry.standaloneListSlotForIndex(
          pendingCount + index,
          totalCount,
        ),
        order: order,
        // Canonical customer authority: snapshot first, map fallback
        // immediately so the first frame already shows the final subtitle.
        customerName: resolveCanonicalOrderCustomer(
          map: order.map,
          customersByMapId: customerNameByMapId,
        ),
        includeApparatusCount: summary == null,
        watermarks: summary != null
            ? _summaryOrderWatermarks(summary, apparatusCatalog, l10n)
            : _orderWatermarks(
                order: order,
                tone: tone,
                apparatusCatalog: apparatusCatalog,
                queueStatesByApparatus: queueStatesByApparatus,
                stageStates: stageStatesByOrderId[orderId] ?? const {},
                l10n: l10n,
              ),
        tone: tone,
        selected: orderId == selectedOrderId,
        marked: selectedOrderIds.contains(orderId),
        onInfo: onInfoOrder == null ? null : () => onInfoOrder!(order),
        onLongPress: () => onLongPressOrder(order),
      );
    }

    if (asSliver) {
      return SliverList(
          delegate: SliverChildBuilderDelegate(
        (context, index) => Padding(
          key: ValueKey(index < pendingRows.length
              ? 'pending-${pendingRows[index].id}'
              : index < pendingCount
                  ? 'pending-${pendingOrders[index - pendingRows.length].id}'
                  : 'order-${orders[index - pendingCount].map.id}'),
          padding: EdgeInsets.only(bottom: rowGap),
          child: buildChild(index),
        ),
        childCount: totalCount,
      ));
    }
    return M3SegmentSpacedColumn(
      children: [
        for (var index = 0; index < totalCount; index++) buildChild(index)
      ],
    );
  }
}

class _OpenedOrderRow extends StatelessWidget {
  const _OpenedOrderRow({
    super.key,
    required this.slot,
    required this.order,
    required this.customerName,
    required this.watermarks,
    required this.tone,
    this.selected = false,
    this.marked = false,
    this.includeApparatusCount = true,
    required this.onInfo,
    required this.onLongPress,
  });
  final M3SegmentVerticalSlot slot;
  final ProductionMapSaved order;
  final String customerName;
  final List<_OrderWatermarkData> watermarks;
  final OrderCardTone tone;
  final bool selected;
  final bool marked;
  final bool includeApparatusCount;
  final VoidCallback? onInfo;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final map = order.map;
    final passed = tone == OrderCardTone.printPreflightPassed;
    final passedForeground = passed ? const Color(0xFF102A0B) : null;
    final subtitle = openedOrderSubtitle(
      map,
      customerName: customerName,
      includeApparatusCount: includeApparatusCount,
      l10n: context.l10n,
    );

    final title = OpenedOrderTitleLine(
      map: map,
      theme: theme,
      scheme: scheme,
      titleColor: passedForeground,
      secondaryColor: passedForeground,
    );

    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: orderCardBackgroundGradient(tone) == null
          ? orderCardBackgroundColor(context, tone)
          : null,
      backgroundGradient: orderCardBackgroundGradient(tone),
      child: InkWell(
        onTap: onInfo,
        onLongPress: onLongPress,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (watermarks.isNotEmpty)
              Positioned.fill(
                child: _OrderWatermark(
                  key: ValueKey(
                    'opened-order-active-watermark-${map.id.trim()}',
                  ),
                  apparatuses: watermarks,
                ),
              ),
            // Cover chapda suzadi (Positioned): qator balandligini faqat
            // matn belgilaydi, rasm o'lchami ta'sir qilmaydi.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: kOrderCoverWidth,
              child: ProductionOrderCoverImage(map: map),
            ),
            if (marked) OrderSelectionMark(id: map.id.trim()),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kOrderCoverWidth + 12,
                8,
                12,
                8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (subtitle.isEmpty)
                          OrderDocumentNumberLine(
                            number: order.documentOrderNumber,
                            numberFirst: false,
                            child: title,
                          )
                        else ...[
                          title,
                          const SizedBox(height: 4),
                          OrderDocumentNumberLine(
                            number: order.documentOrderNumber,
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color:
                                    passedForeground ?? scheme.onSurfaceVariant,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_circle_rounded,
                      key: ValueKey('opened-order-selected-${map.id.trim()}'),
                      color: passedForeground ?? scheme.primary,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OpenedOrderCardRow extends StatelessWidget {
  const OpenedOrderCardRow({
    super.key,
    required this.slot,
    required this.order,
    required this.leading,
    required this.trailing,
    this.onTap,
    this.borderRadiusOverride,
    this.disabled = false,
  });
  final M3SegmentVerticalSlot slot;
  final ProductionMapSaved order;
  final Widget leading;
  final Widget trailing;
  final VoidCallback? onTap;
  final BorderRadius? borderRadiusOverride;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = openedOrderSubtitle(order.map, l10n: context.l10n);
    return TransferListRow(
      slot: slot,
      title: OrderDocumentNumberLine(
        number: subtitle.isEmpty ? order.documentOrderNumber : '',
        numberFirst: false,
        child: OpenedOrderTitleLine(
          map: order.map,
          theme: theme,
          scheme: theme.colorScheme,
        ),
      ),
      subtitle: subtitle,
      buildSubtitle: (line) => OrderDocumentNumberLine(
        number: order.documentOrderNumber,
        child: line,
      ),
      identity: order.map.id,
      leading: leading,
      trailing: trailing,
      onTap: onTap,
      borderRadiusOverride: borderRadiusOverride,
      disabled: disabled,
    );
  }
}

class OpenedOrderTitleLine extends StatelessWidget {
  const OpenedOrderTitleLine(
      {super.key,
      required this.map,
      required this.theme,
      required this.scheme,
      this.titleColor,
      this.secondaryColor});
  final ProductionMapDefinition map;
  final ThemeData theme;
  final ColorScheme scheme;
  final Color? titleColor;
  final Color? secondaryColor;

  @override
  Widget build(BuildContext context) => TransferItemTitle(
        code: openedOrderDisplayCode(map),
        title: openedOrderPrimaryTitle(map, l10n: context.l10n),
        identity: map.id,
        theme: theme,
        scheme: scheme,
        titleColor: titleColor,
        secondaryColor: secondaryColor,
      );
}

class EmptyOpenedOrders extends StatelessWidget {
  const EmptyOpenedOrders({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 120, 24, 0),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
