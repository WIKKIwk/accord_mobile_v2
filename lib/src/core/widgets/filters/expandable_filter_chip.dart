import 'package:material_ui/material_ui.dart';
import '../../localization/urdu_aware_text.dart';

class FilterChipOption<T> {
  const FilterChipOption({
    required this.value,
    required this.label,
    this.key,
    this.onLongPress,
  });

  final T value;
  final String label;
  final Key? key;
  final VoidCallback? onLongPress;
}

class ExpandableFilterChip<T> extends StatelessWidget {
  const ExpandableFilterChip({
    super.key,
    required this.label,
    required this.emptyLabel,
    required this.icon,
    required this.selectedValue,
    this.selectedValues,
    required this.options,
    required this.expanded,
    required this.onToggle,
    required this.onSelect,
    this.padding = const EdgeInsets.fromLTRB(8, 8, 8, 8),
    this.chipKey,
    this.optionKeyPrefix = 'admin-filter-option',
  });

  final String label;
  final String emptyLabel;
  final IconData icon;
  final T? selectedValue;

  /// When supplied, the caller owns the set and toggles values in onSelect.
  final Set<T>? selectedValues;
  final List<FilterChipOption<T>> options;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<T> onSelect;
  final EdgeInsetsGeometry padding;
  final Key? chipKey;
  final String optionKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final values = selectedValues;
    final hasSelection = values?.isNotEmpty ?? (selectedValue != null);
    final selectedLabel = values != null && values.length > 1
        ? '${values.length}'
        : _selectedOption()?.label ?? emptyLabel;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilterChip(
              key: chipKey,
              selected: hasSelection,
              showCheckmark: false,
              label: UrduAwareText('$label: $selectedLabel'),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                color: hasSelection
                    ? scheme.onSecondaryContainer
                    : scheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
              avatar: Icon(
                icon,
                size: 18,
                color: hasSelection
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
              onSelected: (_) => onToggle(),
              selectedColor: scheme.secondaryContainer,
              backgroundColor: scheme.surfaceContainerLowest,
              elevation: 2,
              pressElevation: 2,
              shadowColor: scheme.shadow.withValues(alpha: 0.18),
              side: const BorderSide(color: Colors.transparent),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: const VisualDensity(horizontal: 0, vertical: -1),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              deleteIcon: AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 18,
                  color: hasSelection
                      ? scheme.onSecondaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
              onDeleted: onToggle,
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in options)
                          _AdminExpandableFilterOptionChip<T>(
                            key: option.key ??
                                ValueKey('$optionKeyPrefix-${option.label}'),
                            label: option.label,
                            selected: _isSelected(option.value),
                            onSelect: () => onSelect(option.value),
                            onLongPress: option.onLongPress,
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  bool _isSelected(T value) =>
      selectedValues?.contains(value) ?? (value == selectedValue);

  FilterChipOption<T>? _selectedOption() {
    for (final option in options) {
      if (_isSelected(option.value)) {
        return option;
      }
    }
    return null;
  }
}

class _AdminExpandableFilterOptionChip<T> extends StatelessWidget {
  const _AdminExpandableFilterOptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelect,
    this.onLongPress,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GestureDetector(
      onLongPress: onLongPress,
      child: FilterChip(
        selected: selected,
        showCheckmark: selected,
        checkmarkColor: scheme.onSecondaryContainer,
        label: Text(label),
        labelStyle: theme.textTheme.labelLarge?.copyWith(
          color: selected ? scheme.onSecondaryContainer : scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        onSelected: (_) => onSelect(),
        selectedColor: scheme.secondaryContainer,
        backgroundColor: scheme.surfaceContainerLowest,
        elevation: 2,
        pressElevation: 2,
        shadowColor: scheme.shadow.withValues(alpha: 0.18),
        side: const BorderSide(color: Colors.transparent),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -1),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    );
  }
}
