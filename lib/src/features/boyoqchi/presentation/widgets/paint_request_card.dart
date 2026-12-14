import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/lists/m3_segmented_list.dart';
import '../../logic/paint_request_labels.dart';
import '../../models/returned_paint_models.dart';

class PaintRequestCard extends StatelessWidget {
  const PaintRequestCard({
    super.key,
    required this.request,
    required this.slot,
    required this.expanded,
    required this.onExpandedChanged,
    required this.details,
  });

  final ReturnedPaintRequest request;
  final M3SegmentVerticalSlot slot;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final Widget details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return M3ExpandableFilledSurface(
      slot: slot,
      cornerRadius: M3SegmentedListGeometry.cornerRadiusForSlot(slot),
      expanded: expanded,
      onExpandedChanged: onExpandedChanged,
      headerPadding: const EdgeInsetsDirectional.fromSTEB(16, 15, 12, 15),
      header: Row(
        children: [
          Expanded(
            child: Text(
              paintRequestOrderLabel(request),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      expandedChild: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: details,
      ),
    );
  }
}
