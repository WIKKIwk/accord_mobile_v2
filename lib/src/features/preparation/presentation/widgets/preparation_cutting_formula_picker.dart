import 'package:material_ui/material_ui.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/search/search_normalizer.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../models/preparation_models.dart';

typedef PreparationCuttingFormulaChoice = ({
  String id,
  String name,
  String materialId,
  String materialName,
});

typedef _RecipeOption = ({
  PreparationFormulaCatalogEntry entry,
  PreparationResponsibility material,
});

Future<PreparationCuttingFormulaChoice?> showPreparationCuttingFormulaPicker({
  required BuildContext context,
  required String? materialId,
  required bool Function() current,
  Iterable<String> assignedMaterialIds = const [],
  Future<bool?> Function(BuildContext, PreparationFormulaCatalogEntry)? confirm,
}) {
  Future<List<PreparationFormulaCatalogEntry>>? catalogRequest;
  final allowedMaterials = {
    for (final id in materialId == null ? assignedMaterialIds : [materialId])
      id.toLowerCase(): id,
  };
  String subtitle(_RecipeOption option) {
    final entry = option.entry;
    return [
      if (entry.materialOnly || materialId == null || entry.additionalMaterials.isNotEmpty)
        option.material.materialName,
      entry.code,
      if (!entry.materialOnly)
        entry.setName.isEmpty ? entry.productTitle : entry.setName,
      ...entry.orderCodes,
    ].where((text) => text.isNotEmpty).join(' • ');
  }

  return showModalBottomSheet<PreparationCuttingFormulaChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    sheetAnimationStyle: kM3PickerSheetAnimation,
    builder: (sheetContext) => M3AsyncPickerSheet<_RecipeOption>(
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
              .where((entry) => entry.sharesComplete)
              .expand((entry) => entry.compatibleMaterials
                  .where((item) => allowedMaterials.containsKey(item.materialId.toLowerCase()))
                  .map((item) => (entry: entry, material: item)))
              .where((option) =>
                  searchMatches(query, [option.entry.name, subtitle(option)]))
              .skip(offset)
              .take(limit)
              .toList();
        } catch (_) {
          catalogRequest = null;
          rethrow;
        }
      },
      itemTitle: (option) => option.entry.name,
      itemSubtitle: subtitle,
      itemKey: (option) => (option.entry.id, option.material.materialId),
      onSelected: (option) async {
        final (:entry, :material) = option;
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
          Navigator.of(sheetContext).pop((
            id: entry.id,
            name: entry.name,
            materialId: allowedMaterials[material.materialId.toLowerCase()]!,
            materialName: material.materialName,
          ));
        }
      },
    ),
  );
}
