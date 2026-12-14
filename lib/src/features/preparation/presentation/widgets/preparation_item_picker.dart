import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/pickers/m3_picker_sheet.dart';

Future<T?> pickPreparationItem<T>(BuildContext context,
        {required String title,
        required List<T> items,
        required String Function(T) label,
        required String Function(T) subtitle,
        String Function(T)? searchText}) =>
    showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        sheetAnimationStyle: kM3PickerSheetAnimation,
        builder: (sheetContext) => M3AsyncPickerSheet<T>(
            title: title,
            hintText: 'Qidirish',
            pageSize: 50,
            loadPage: (query, offset, limit) async => items
                .where((item) => (searchText?.call(item) ??
                        '${label(item)} ${subtitle(item)}')
                    .toLowerCase()
                    .contains(query.trim().toLowerCase()))
                .skip(offset)
                .take(limit)
                .toList(),
            itemTitle: label,
            itemSubtitle: subtitle,
            onSelected: (item) => Navigator.of(sheetContext).pop(item)));
