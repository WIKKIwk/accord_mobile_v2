part of 'preparation_screen.dart';

class PreparationFormulaCatalogScreen extends PreparationFormulaOrdersScreen {
  const PreparationFormulaCatalogScreen({super.key})
      : super(initialSaved: true);
}

enum _RecipeAction { materials, rename, delete }

Future<bool> _catalogRecipeActions(
  BuildContext context,
  PreparationFormulaCatalogEntry entry,
) async {
  final scope = currentSessionReadScope();
  final action = await showSpringBottomSheet<_RecipeAction>(
    context: context,
    builder: (_) => AppActionSheet<_RecipeAction>(
      title: entry.name,
      subtitle: entry.code,
      actions: [
        if (entry.materialId.isNotEmpty)
          const AppActionSheetAction(
            title: 'Mos xomashyolar',
            icon: Icons.checklist_rounded,
            value: _RecipeAction.materials,
          ),
        const AppActionSheetAction(
          title: 'Nomini o‘zgartirish',
          icon: Icons.drive_file_rename_outline,
          value: _RecipeAction.rename,
        ),
        const AppActionSheetAction(
          title: 'O‘chirish',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          value: _RecipeAction.delete,
        ),
      ],
    ),
  );
  if (action == null ||
      !context.mounted ||
      scope != currentSessionReadScope()) {
    return false;
  }
  if (action == _RecipeAction.materials) {
    return _selectRecipeMaterials(context, entry);
  }
  if (action == _RecipeAction.delete) {
    final confirmed = await confirmPreparationFormulaDelete(
      context,
      entry.name,
      wholeRecipe: true,
    );
    if (confirmed != true || !context.mounted || scope != currentSessionReadScope()) {
      return false;
    }
    try {
      final archived = await MobileApi.instance.preparationDeleteCatalogVariant(entry.id);
      if (!context.mounted || scope != currentSessionReadScope()) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: UrduAwareText(archived ? 'Formula arxivlandi' : 'Formula o‘chirildi')),
      );
      return true;
    } catch (error) {
      if (context.mounted && scope == currentSessionReadScope()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_formulaPageError(error))),
        );
      }
      // The server may have committed the deletion before a lost response.
      return true;
    }
  }
  final saved = await showPreparationFormulaRenameDialog(
    context,
    variantId: entry.id,
    name: entry.name,
    productCode: entry.productCode,
    materialId: entry.materialId,
  );
  return saved != null && scope == currentSessionReadScope();
}

Future<bool> _selectRecipeMaterials(
  BuildContext context,
  PreparationFormulaCatalogEntry entry,
) async {
  final scope = currentSessionReadScope();
  bool current() => context.mounted && scope == currentSessionReadScope();
  try {
    final snapshot = await MobileApi.instance.preparationSnapshot();
    if (!context.mounted || !current()) return false;
    final primary = _formulaMaterialKey(entry.materialId);
    final assigned = {
      for (final item in snapshot.responsibilities)
        _formulaMaterialKey(item.materialId): item,
    };
    final base = assigned.remove(primary);
    if (base == null || assigned.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(base == null
            ? 'Formulaning asosiy xomashyosi sizga biriktirilmagan.'
            : 'Sizga boshqa xomashyo biriktirilmagan.'),
      ));
      return false;
    }
    final initial = entry.additionalMaterials
        .map((item) => _formulaMaterialKey(item.materialId))
        .where(assigned.containsKey)
        .toSet();
    final selected = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (sheet) => M3AsyncPickerSheet<PreparationResponsibility>(
        title: 'Mos xomashyolar',
        supportingText: '${entry.name} · Asosiy xomashyo: ${base.materialName}\n'
            'Qo‘shimcha xomashyolarni belgilang. Formula tarkibi hammasi uchun umumiy.',
        hintText: 'Xomashyo qidirish',
        multiSelectOnTap: true,
        initialSelectedKeys: initial,
        // Hydrate every checked material before a search narrows the list.
        pageSize: assigned.length + 1,
        loadPage: (query, offset, limit) async => assigned.values
            .where((item) => searchMatches(query, [item.materialName, item.materialId]))
            .skip(offset)
            .take(limit)
            .toList(),
        itemKey: (item) => _formulaMaterialKey(item.materialId),
        itemTitle: (item) => item.materialName,
        itemSubtitle: (_) => '',
        selectedCountLabel: (count) => 'Mos xomashyolar · ${count + 1}',
        confirmSelectionTooltip: 'Xomashyolarni saqlash',
        onSelected: (_) {},
        onMultiSelected: (items) => Navigator.of(sheet).pop({
          for (final item in items) _formulaMaterialKey(item.materialId),
        }),
      ),
    );
    if (selected == null || !current() ||
        (initial.length == selected.length && initial.containsAll(selected))) {
      return false;
    }
    await MobileApi.instance.preparationUpdateFormulaMaterials(
      variantId: entry.id,
      additionalMaterialIds: selected,
    );
    if (!context.mounted || !current()) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mos xomashyolar saqlandi')),
    );
    return true;
  } catch (error) {
    if (context.mounted && current()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_formulaPageError(error))),
      );
    }
    return false;
  }
}
