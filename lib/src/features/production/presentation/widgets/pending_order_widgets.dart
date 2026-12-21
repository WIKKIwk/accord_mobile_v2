import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../calculator/order_calculator_screen.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';
import '../../../../core/localization/urdu_aware_text.dart';

class PendingOrderCard extends StatelessWidget {
  const PendingOrderCard({
    super.key,
    required this.order,
    required this.onTap,
    this.slot = M3SegmentVerticalSlot.top,
  });
  final PendingOrder order;
  final VoidCallback onTap;
  final M3SegmentVerticalSlot slot;

  @override
  Widget build(BuildContext context) => _PendingOrderCardContent(
      id: order.id,
      code: order.template.orderNumber,
      title: order.template.product,
      customer: order.template.customer,
      imageId: order.template.imageId,
      kg: order.template.kg,
      slot: slot,
      onTap: onTap);
}

/// An overlay keeps the cover, text width and row height stable during selection.
class OrderSelectionMark extends StatelessWidget {
  const OrderSelectionMark({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: 0, top: 0, bottom: 0, width: kOrderCoverWidth,
      child: IgnorePointer(child: ColoredBox(
        color: scheme.primaryContainer.withValues(alpha: 0.88),
        child: Icon(Icons.check_circle_rounded,
          key: ValueKey('opened-order-selected-$id'),
          color: scheme.onPrimaryContainer),
      )),
    );
  }
}

class PendingOrderSummaryCard extends StatelessWidget {
  const PendingOrderSummaryCard(
      {super.key,
      required this.row,
      required this.onTap,
      this.selected = false,
      this.onLongPress,
      this.slot = M3SegmentVerticalSlot.top});
  final AdminPendingOrderListRow row;
  final bool selected;
  final VoidCallback? onLongPress;
  final VoidCallback onTap;
  final M3SegmentVerticalSlot slot;
  @override
  Widget build(BuildContext context) => _PendingOrderCardContent(
      id: row.id,
      selected: selected,
      onLongPress: onLongPress,
      code: row.code,
      title: row.title,
      customer: row.customerName,
      imageId: row.imageId,
      kg: row.kg,
      slot: slot,
      onTap: onTap);
}

class _PendingOrderCardContent extends StatelessWidget {
  const _PendingOrderCardContent(
      {this.selected = false,
      this.onLongPress,
      required this.id,
      required this.code,
      required this.title,
      required this.customer,
      required this.imageId,
      required this.kg,
      required this.slot,
      required this.onTap});
  final bool selected;
  final VoidCallback? onLongPress;
  final String id, code, title, customer, imageId;
  final double kg;
  final M3SegmentVerticalSlot slot;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final imageUrl = Uri.parse(
      '${MobileApi.baseUrl}/v1/mobile/admin/pending-orders/image',
    ).replace(queryParameters: {
      'id': id,
      if (imageId.trim().isNotEmpty) 'image_id': imageId.trim(),
    }).toString();
    final subtitle = '$customer · $kg kg · Chala buyurtma';
    final codeStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.2,
    );
    return M3SegmentFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      backgroundColor: theme.brightness == Brightness.dark
          ? const Color(0xFF3D2859)
          : const Color(0xFFEDE0FF),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: kOrderCoverWidth,
            child: OrderCoverThumb(
              imageUrl: imageUrl,
              displayName: title,
              heroTag: 'pending-order-cover-$id',
            ),
          ),
          if (selected) OrderSelectionMark(id: id),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                kOrderCoverWidth + 12, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: code, style: codeStyle),
                          TextSpan(
                            text: ' • ',
                            style: codeStyle?.copyWith(
                              color: scheme.outline,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.productionText('worker.order.info'),
                  onPressed: onTap,
                  icon: Icon(
                    Icons.info_outline_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PendingOrderDetailSheet extends StatefulWidget {
  const PendingOrderDetailSheet({super.key, required this.order});
  final PendingOrder order;
  @override
  State<PendingOrderDetailSheet> createState() =>
      _PendingOrderDetailSheetState();
}

class _PendingOrderDetailSheetState extends State<PendingOrderDetailSheet> {
  late final Future<Uint8List> _image =
      MobileApi.instance.pendingOrderImage(widget.order.id);
  bool _opening = false;
  @override
  Widget build(BuildContext context) {
    final t = widget.order.template;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            18, 12, 18, 18 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                      child: UrduAwareText('№${t.orderNumber} · Chala buyurtma',
                          style: Theme.of(context).textTheme.titleLarge)),
                  IconButton(
                      onPressed: () => Navigator.pop(context, false),
                      icon: const Icon(Icons.close)),
                ]),
                FutureBuilder<Uint8List>(
                    future: _image,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Padding(
                            padding: EdgeInsets.all(8),
                            child: UrduAwareText('Rasm yuklanmadi'));
                      }
                      if (!snapshot.hasData) {
                        return const SizedBox(
                            height: 80,
                            child: Center(child: CircularProgressIndicator()));
                      }
                      return ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(snapshot.data!,
                              height: 180, fit: BoxFit.contain));
                    }),
                const SizedBox(height: 16),
                for (final row in <(String, String)>[
                  ('Mijoz', t.customer),
                  ('Mahsulot', t.product),
                  ('Holat', t.status),
                  if (t.productionOptions != null) ...[
                    (
                      'Bosma',
                      t.productionOptions!.printMethod == 'flexo'
                          ? 'Flexo'
                          : 'Temir'
                    ),
                    (
                      'Holodniy kley',
                      t.productionOptions!.coldGlue ? 'Ha' : 'Yo‘q'
                    ),
                    if (t.productionOptions!.diameterMm != null)
                      ('Diametr', '${t.productionOptions!.diameterMm} mm'),
                  ],
                  ('Tiraj', '${t.kg} kg'),
                  ('1 kadrdagi o‘lcham', '${t.frameProductSizeMm} mm'),
                  ('Kadr soni', '${t.frameCount} ta'),
                  (
                    'Material',
                    t.effectiveLayers
                        .map((l) => '${l.material} ${l.micron}')
                        .join(' + ')
                  ),
                  ('Menejer', widget.order.managerName),
                ])
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 125, child: Text(row.$1)),
                          Expanded(
                              child: Text(row.$2, textAlign: TextAlign.end))
                        ],
                      )),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _opening
                      ? null
                      : () async {
                          setState(() => _opening = true);
                          final completed = await Navigator.of(context)
                              .push<bool>(MaterialPageRoute(
                                  builder: (_) => OrderCalculatorScreen(
                                      template: t,
                                      pendingOrderId: widget.order.id)));
                          if (!context.mounted) return;
                          if (completed == true) {
                            Navigator.pop(context, true);
                          } else {
                            setState(() => _opening = false);
                          }
                        },
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: const Color(0xFF7043A5)),
                  child: const UrduAwareText('Order ochishni tugallash'),
                ),
              ]),
        ),
      ),
    );
  }
}
