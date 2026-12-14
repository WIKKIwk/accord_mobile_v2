import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/search/search_normalizer.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../models/preparation_models.dart';

Future<PreparationFormulaCatalogEntry?> showPreparationCuttingFormulaPicker({
  required BuildContext context,
  required String? materialId,
  required bool Function() current,
  Iterable<String> assignedMaterialIds = const [],
  Future<bool?> Function(BuildContext, PreparationFormulaCatalogEntry)? confirm,
}) {
  Future<List<PreparationFormulaCatalogEntry>>? catalogRequest;
  final allowedMaterials = {
    if (materialId != null)
      materialId.toLowerCase()
    else
      ...assignedMaterialIds.map((id) => id.toLowerCase()),
  };
  String subtitle(PreparationFormulaCatalogEntry entry) => [
        entry.code,
        if (entry.materialOnly || materialId == null) entry.materialName,
        if (!entry.materialOnly)
          entry.setName.isEmpty ? entry.productTitle : entry.setName,
        ...entry.orderCodes,
      ].where((text) => text.isNotEmpty).join(' • ');

  return showModalBottomSheet<PreparationFormulaCatalogEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    sheetAnimationStyle: kM3PickerSheetAnimation,
    builder: (sheetContext) =>
        M3AsyncPickerSheet<PreparationFormulaCatalogEntry>(
      title: 'Shnek formulasini tanlang',
      hintText: 'Formula nomi, kodi yoki buyurtmani qidirish',
      supportingText: materialId == null
          ? 'Biriktirilgan xomashyolarning ulushlari to‘liq formulalari'
          : 'Shu xomashyo uchun ulushlari to‘liq formulalar',
      pageSize: 80,
      loadPage: (query, offset, limit) async {
        if (!current()) throw StateError('Akkaunt o‘zgargan');
        try {
          final entries = await (catalogRequest ??=
              MobileApi.instance.preparationFormulaCatalog());
          if (!current()) throw StateError('Akkaunt o‘zgargan');
          return entries
              .where((entry) =>
                  allowedMaterials.contains(entry.materialId.toLowerCase()) &&
                  entry.sharesComplete &&
                  searchMatches(query, [entry.name, subtitle(entry)]))
              .skip(offset)
              .take(limit)
              .toList();
        } catch (_) {
          catalogRequest = null;
          rethrow;
        }
      },
      itemTitle: (entry) => entry.name,
      itemSubtitle: subtitle,
      itemKey: (entry) => entry.id,
      onSelected: (entry) async {
        if (!current() || ModalRoute.of(sheetContext)?.isCurrent != true) {
          return;
        }
        FocusScope.of(sheetContext).unfocus();
        final accepted =
            confirm == null || (await confirm(sheetContext, entry)) == true;
        if (accepted &&
            current() &&
            sheetContext.mounted &&
            ModalRoute.of(sheetContext)?.isCurrent == true) {
          Navigator.of(sheetContext).pop(entry);
        }
      },
    ),
  );
}
