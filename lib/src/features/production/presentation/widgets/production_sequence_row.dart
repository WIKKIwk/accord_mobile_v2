import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/display/marquee_text.dart';
import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../../core/widgets/transfer/transfer_list.dart';
import '../../../shared/presentation/widgets/order_image_thumb.dart';
import 'order_document_number_label.dart';

const productionSequenceFrozenAccent = Color(0xFFC62828);
const productionSequenceInProgressAccent = Color(0xFF2E7D32);
const productionSequencePausedAccent = Color(0xFFF9A825);

Color productionSequenceTint(BuildContext context, Color accent) {
  final theme = Theme.of(context);
  final opacity = theme.brightness == Brightness.dark ? 0.30 : 0.16;
  return Color.alphaBlend(
    accent.withValues(alpha: opacity),
    theme.colorScheme.surfaceContainerLowest,
  );
}

Future<T?> showProductionSequenceActions<T>({
  required BuildContext context,
  required List<Widget> Function(BuildContext) actions,
}) =>
    showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: actions(context),
          ),
        ),
      ),
    );

/// The row used in production queues. Callers supply the job labels and cover
/// without converting the job into a production map.
class ProductionSequenceRow extends StatelessWidget {
  const ProductionSequenceRow({
    super.key,
    required this.slot,
    required this.identity,
    required this.index,
    this.showIndex = true,
    required this.cover,
    required this.title,
    required this.subtitle,
    this.subtitleColor,
    this.documentOrderNumber = '',
    this.backgroundColor,
    this.backgroundGradient,
    this.statusLabel,
    this.statusBackgroundColor,
    this.statusForegroundColor,
    this.dragHandle,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  final M3SegmentVerticalSlot slot;
  final String identity;
  final int index;
  final bool showIndex;
  final Widget cover;
  final Widget title;
  final String subtitle;
  final String documentOrderNumber;
  final Color? subtitleColor;
  final Color? backgroundColor;
  final Gradient? backgroundGradient;
  final String? statusLabel;
  final Color? statusBackgroundColor;
  final Color? statusForegroundColor;
  final Widget? dragHandle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = M3SegmentedListGeometry.borderRadius(
      slot,
      M3SegmentedListGeometry.cornerRadiusForSlot(slot),
    );
    final status = statusLabel?.trim();

    return Material(
      color: backgroundColor ??
          (backgroundGradient == null
              ? scheme.surfaceContainerLowest
              : Colors.transparent),
      elevation: 2,
      shadowColor: scheme.shadow.withValues(alpha: 0.16),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          children: [
            if (backgroundGradient != null)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: backgroundGradient),
                ),
              ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: kOrderCoverWidth,
              child: cover,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kOrderCoverWidth + 12,
                8,
                12,
                8,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 45),
                child: Row(
                  children: [
                    if (showIndex) ...[
                      TransferIndexBadge(index: index),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OrderDocumentNumberLine(
                            number: subtitle.isEmpty ? documentOrderNumber : '',
                            numberFirst: false,
                            child: title,
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            OrderDocumentNumberLine(
                              number: documentOrderNumber,
                              child: OverflowMarqueeText(
                                text: subtitle,
                                startDelay: Duration(
                                  milliseconds: 1000 +
                                      (identity.hashCode.abs() % 5) * 350,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color:
                                      subtitleColor ?? scheme.onSurfaceVariant,
                                  height: 1.05,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (status != null && status.isNotEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: statusBackgroundColor ??
                                scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            child: Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: statusForegroundColor ??
                                    scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (dragHandle case final handle?) handle,
                    if (trailing case final widget?)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: widget,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
