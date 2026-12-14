import 'package:material_ui/material_ui.dart';

import '../../localization/app_localizations.dart';
import '../lists/m3_segmented_list.dart';

Future<T?> showWorkMapApparatusPicker<T extends Object>({
  required BuildContext context,
  required List<T> options,
  required String Function(T option) optionTitle,
  String? Function(T option)? optionSubtitle,
  bool Function(T option)? isSelected,
  String? emptyMessage,
}) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final height =
            (MediaQuery.sizeOf(context).height * 0.52).clamp(360.0, 520.0);
        return SafeArea(
          child: SizedBox(
            height: height.toDouble(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    context.l10n
                        .productionText('worker.queue.select_apparatus'),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: options.isEmpty && emptyMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child:
                                Text(emptyMessage, textAlign: TextAlign.center),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          children: [
                            M3SegmentSpacedColumn(
                              children: [
                                for (final (index, option) in options.indexed)
                                  _ApparatusPickerRow(
                                    slot: M3SegmentedListGeometry
                                        .standaloneListSlotForIndex(
                                            index, options.length),
                                    title: optionTitle(option),
                                    subtitle: optionSubtitle?.call(option),
                                    selected: isSelected?.call(option) ?? false,
                                    onTap: () =>
                                        Navigator.of(context).pop(option),
                                  ),
                              ],
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );

class _ApparatusPickerRow extends StatelessWidget {
  const _ApparatusPickerRow({
    required this.slot,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final M3SegmentVerticalSlot slot;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = M3SegmentedListGeometry.borderRadius(
      slot,
      M3SegmentedListGeometry.cornerRadiusForSlot(slot),
    );
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 8, 9),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 32,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.surface.withValues(alpha: 0.72)
                        : scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.precision_manufacturing_rounded,
                      color: scheme.onPrimaryContainer, size: 17),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle case final subtitle?) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 22, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
