import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/forms/labeled_picker_field.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';

class ItemGroupPickerField extends StatelessWidget {
  const ItemGroupPickerField({
    super.key,
    required this.label,
    required this.placeholder,
    required this.hintText,
    required this.value,
    required this.groups,
    required this.enabled,
    required this.onChanged,
    this.sheetTitle,
  });

  final String label;
  final String placeholder;
  final String hintText;
  final String? value;
  final List<String> groups;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final String? sheetTitle;

  @override
  Widget build(BuildContext context) {
    return LabeledPickerField(
      label: label,
      value: value,
      placeholder: placeholder,
      enabled: enabled && groups.isNotEmpty,
      onTap: () async {
        final selected = await showItemGroupPicker(
          context: context,
          title: sheetTitle ?? label,
          hintText: hintText,
          groups: groups,
        );
        if (context.mounted && selected != null) onChanged(selected);
      },
    );
  }
}

Future<String?> showItemGroupPicker({
  required BuildContext context,
  required String title,
  required String hintText,
  required List<String> groups,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isDismissible: true,
    enableDrag: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    sheetAnimationStyle: kM3PickerSheetAnimation,
    builder: (context) {
      return M3AsyncPickerSheet<String>(
        title: title,
        hintText: hintText,
        pageSize: 50,
        loadPage: (query, offset, limit) async {
          final normalizedQuery = query.trim().toLowerCase();
          final filtered = normalizedQuery.isEmpty
              ? groups
              : groups.where((group) {
                  return group.toLowerCase().contains(normalizedQuery);
                }).toList(growable: false);
          return filtered.skip(offset).take(limit).toList(growable: false);
        },
        itemTitle: (group) => group,
        itemSubtitle: (_) => '',
        onSelected: (group) => Navigator.of(context).pop(group),
      );
    },
  );
}
