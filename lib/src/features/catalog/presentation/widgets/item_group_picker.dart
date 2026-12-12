import 'package:flutter/material.dart';

import '../../../../core/widgets/pickers/m3_picker_sheet.dart';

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
