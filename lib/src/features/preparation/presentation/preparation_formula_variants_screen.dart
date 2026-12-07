import 'package:flutter/material.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/urdu_aware_text.dart';
import '../../../core/search/search_normalizer.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/spring_bottom_sheet.dart';
import '../../../core/widgets/lists/m3_segmented_list.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../admin/presentation/widgets/admin_catalog_list_row.dart';
import '../../admin/presentation/widgets/admin_create_hub_sheet.dart';
import '../../werka/presentation/widgets/m3_picker_sheet.dart';
import '../models/preparation_models.dart';
import 'preparation_navigation.dart';
import 'preparation_order_formula_screen.dart';

class PreparationFormulaVariantsScreen extends StatefulWidget {
  const PreparationFormulaVariantsScreen(
      {super.key,
      required this.orderId,
      required this.orderCode,
      required this.productCode,
      required this.productTitle,
      required this.materialId,
      required this.materialName,
      this.customerName})
      : onChanged = null;

  PreparationFormulaVariantsScreen.material({
    super.key,
    required String materialId,
    required this.materialName,
    this.onChanged,
  })  : materialId = materialId.trim().toLowerCase(),
        orderId = '',
        orderCode = '',
        productCode = preparationMaterialRecipeScope(materialId),
        productTitle = materialName,
        customerName = null;

  final String orderId,
      orderCode,
      productCode,
      productTitle,
      materialId,
      materialName;
  final String? customerName;
  final VoidCallback? onChanged;

  @override
  State<PreparationFormulaVariantsScreen> createState() =>
      _PreparationFormulaVariantsScreenState();
}

class _PreparationFormulaVariantsScreenState
    extends State<PreparationFormulaVariantsScreen> {
  List<PreparationFormulaVariant> _variants = [];
  late final _scope = currentSessionReadScope();
  bool get _sameScope => _scope == currentSessionReadScope();
  bool _loading = true, _creating = false, _opening = false, _copying = false;
  bool _removing = false;
  String? _error;
  bool get _hasOrder => widget.orderId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_sameScope || _removing) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final variants = await MobileApi.instance.preparationFormulaVariants(
          productCode: widget.productCode, materialId: widget.materialId,
          orderId: widget.orderId);
      if (mounted && _sameScope) setState(() => _variants = variants);
    } catch (error) {
      if (mounted) {
        setState(() => _error = preparationFormulaErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(PreparationFormulaVariant variant, {bool edit = false}) async {
    if (_opening || !_sameScope) return;
    _opening = true;
    await Navigator.of(context).push(PreparationOrderFormulaScreen.route(
      orderId: widget.orderId,
      orderCode: widget.orderCode,
      productCode: widget.productCode,
      productTitle: widget.productTitle,
      materialId: widget.materialId,
      materialName: widget.materialName,
      customerName: widget.customerName,
      variantId: variant.id,
      variantName: variant.name,
      variantCode: variant.code,
      manageSavedFormula: !_hasOrder,
      allowAddingFormula: !_hasOrder,
      openEditorOnLoad: edit,
      onChanged: widget.onChanged,
    ));
    _opening = false;
    if (mounted) await _load();
  }

  Future<void> _create() async {
    if (_creating || _opening || _removing || !_sameScope) return;
    setState(() => _creating = true);
    final variant = await showPreparationFormulaCreateDialog(
      context,
      productCode: widget.productCode,
      materialId: widget.materialId,
    );
    if (!mounted || !_sameScope) return;
    setState(() {
      _creating = false;
      if (variant != null && !_variants.any((v) => v.id == variant.id)) {
        _variants = [..._variants, variant];
      }
    });
    if (variant != null) {
      widget.onChanged?.call();
      await _open(variant);
    }
  }

  Future<void> _reuse() async {
    if (_creating || _opening || _removing || !_sameScope) return;
    setState(() => _creating = true);
    Future<List<PreparationFormulaCatalogEntry>>? catalogRequest;
    String subtitle(PreparationFormulaCatalogEntry entry) => [
      if (entry.code.isNotEmpty) entry.code,
      entry.materialName,
      if (!entry.materialOnly) entry.productTitle,
      if (!entry.materialOnly &&
          entry.setName.isNotEmpty &&
          entry.setName != entry.productTitle)
        entry.setName,
      if (!entry.materialOnly) entry.productCode,
      if (entry.orderCodes.isNotEmpty)
        'Buyurtmalar: ${entry.orderCodes.join(', ')}',
    ].join(' • ');
    try {
      final source = await showModalBottomSheet<PreparationFormulaCatalogEntry>(
        context: context,
        isDismissible: true,
        enableDrag: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.32),
        sheetAnimationStyle: kM3PickerSheetAnimation,
        builder: (sheetContext) => M3AsyncPickerSheet<PreparationFormulaCatalogEntry>(
          key: const ValueKey('preparation-variant-reuse-picker'),
          title: 'Shnek formulasini tanlang',
          hintText: 'Formula nomi, kodi yoki buyurtmani qidirish',
          autofocus: true,
          pageSize: 80,
          loadPage: (query, offset, limit) async {
            if (!_sameScope) throw StateError('Akkaunt o‘zgargan');
            try {
              final entries = await (catalogRequest ??=
                  (_hasOrder
                      ? MobileApi.instance.preparationFormulaCatalog(
                          productCode: widget.productCode,
                          materialId: widget.materialId,
                          orderId: widget.orderId,
                        )
                      : MobileApi.instance.preparationFormulaCatalog()));
              if (!_sameScope) throw StateError('Akkaunt o‘zgargan');
              return entries
                  .where((entry) =>
                      (_hasOrder ||
                          (entry.productCode != widget.productCode &&
                              entry.materialId.trim().toLowerCase() ==
                                  widget.materialId)) &&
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
          onSelected: (entry) => Navigator.of(sheetContext).pop(entry),
        ),
      );
      if (!mounted || !_sameScope || source == null) return;
      setState(() => _copying = true);
      final variant = await MobileApi.instance.preparationReuseFormulaVariant(
        productCode: widget.productCode,
        materialId: widget.materialId,
        sourceVariantId: source.id,
        orderId: widget.orderId,
      );
      if (!mounted || !_sameScope) return;
      widget.onChanged?.call();
      setState(() {
        _creating = false;
        _copying = false;
        _variants = [..._variants.where((entry) => entry.id != variant.id), variant];
      });
      await _open(variant);
    } catch (error) {
      if (mounted && _sameScope) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _creating = false;
          _copying = false;
        });
      }
    }
  }

  Future<void> _actions(PreparationFormulaVariant variant) async {
    if (_loading || _creating || _opening || _removing || !_sameScope) return;
    setState(() => _creating = true);
    final action = await showSpringBottomSheet<String>(
      context: context,
      builder: (_) => AppActionSheet<String>(
        title: variant.name,
        subtitle: variant.code,
        actions: [
          const AppActionSheetAction(
              title: 'Tahrirlash', icon: Icons.edit_outlined, value: 'edit'),
          if (_hasOrder)
            const AppActionSheetAction(
                title: 'O‘chirish',
                icon: Icons.delete_outline_rounded,
                value: 'delete',
                destructive: true),
          const AppActionSheetAction(
            title: 'Nomini o‘zgartirish',
            icon: Icons.drive_file_rename_outline,
            value: 'rename',
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (!_sameScope) return;
    if (action == 'edit') await _open(variant, edit: true);
    if (action == 'delete') await _remove(variant);
    if (action == 'rename') await _rename(variant);
  }

  Future<void> _rename(PreparationFormulaVariant variant) async {
    setState(() => _creating = true);
    try {
      final saved = await showPreparationFormulaRenameDialog(
        context,
        variantId: variant.id,
        name: variant.name,
        productCode: widget.productCode,
        materialId: widget.materialId,
        orderId: widget.orderId,
      );
      if (!mounted || !_sameScope || saved == null) return;
      widget.onChanged?.call();
      setState(() => _variants = [
        for (final entry in _variants)
          if (entry.id == saved.id) saved else entry,
      ]);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _remove(PreparationFormulaVariant variant) async {
    final confirmed = await showM3ConfirmDialog(
      context: context,
      title: 'Shnek formulasini olib tashlash',
      message: '${variant.name} shnek formulasi ${widget.orderCode} buyurtmasidan olib tashlanadi.',
      cancelLabel: 'Bekor qilish',
      confirmLabel: 'O‘chirish',
      confirmButtonKey: const ValueKey('preparation-variant-remove-confirm'),
      destructive: true,
    );
    if (confirmed != true || !mounted || !_sameScope || _removing) return;
    setState(() => _removing = true);
    try {
      await MobileApi.instance.preparationRemoveFormulaVariantFromOrder(
        orderId: widget.orderId, productCode: widget.productCode,
        materialId: widget.materialId, variantId: variant.id,
      );
      if (!mounted || !_sameScope) return;
      setState(() => _variants = _variants.where((entry) => entry.id != variant.id).toList());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${variant.name} buyurtmadan olib tashlandi')),
      );
    } catch (error) {
      if (mounted && _sameScope) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppShell(
        title: 'Shnek formulalar',
        subtitle: _hasOrder
            ? '${widget.materialName} • ${widget.orderCode}'
            : widget.materialName,
        nativeTopBar: true,
        contentPadding: EdgeInsets.zero,
        bottom: PreparationDock(primaryFabActions: [
          AdminFabMenuAction(
            title: 'Variant qo‘shish',
            icon: Icons.add_rounded,
            onTap: _create,
          ),
          AdminFabMenuAction(
            title: 'Qidirib variant qo‘shish',
            icon: Icons.manage_search_rounded,
            onTap: _reuse,
          ),
        ]),
        child: _loading
            ? const Center(child: AppLoadingIndicator())
            : AppRefreshIndicator(
                onRefresh: _load,
                allowRefreshOnShortContent: true,
                child: ListView(
                  physics: const TopRefreshScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 136),
                  children: [
                    if (_copying || _removing) const LinearProgressIndicator(),
                    if (_hasOrder)
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: UrduAwareText(
                              '${widget.orderCode} • ${widget.productTitle}',
                              style: Theme.of(context).textTheme.titleSmall)),
                    if (_error != null)
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(children: [
                            Text(_error!),
                            TextButton(
                                onPressed: _load,
                                child: const UrduAwareText('Qayta urinish')),
                          ])),
                    if (_variants.isEmpty && _error == null)
                      const Padding(
                          padding: EdgeInsets.all(16),
                          child: UrduAwareText(
                              'Hali shnek varianti yo‘q. FAB orqali variant qo‘shing.')),
                    M3SegmentSpacedColumn(children: [
                      for (var i = 0; i < _variants.length; i++)
                        AdminCatalogListRow(
                          key: ValueKey(
                              'preparation-formula-variant-${_variants[i].id}'),
                          slot: M3SegmentedListGeometry
                              .standaloneListSlotForIndex(i, _variants.length),
                          icon: Icons.functions_rounded,
                          title: _variants[i].name,
                          subtitle: [
                            if (_variants[i].code.isNotEmpty) _variants[i].code,
                            _variants[i].formulaCount == 0
                                ? 'Tarkib hali kiritilmagan'
                                : '${_variants[i].formulaCount} ta ichki formula • ${_variants[i].sharesComplete ? 'jami 100%' : 'ulushlar belgilanmagan'}',
                          ].join(' • '),
                          onTap: _creating || _opening || _removing
                              ? null
                              : () => _open(_variants[i]),
                          onLongPress: _creating || _opening || _removing
                              ? null
                              : () => _actions(_variants[i]),
                        ),
                    ]),
                  ],
                ),
              ),
      );
}

Future<PreparationFormulaVariant?> showPreparationFormulaCreateDialog(
  BuildContext context, {
  required String productCode,
  required String materialId,
}) {
  final requestId = newPreparationRequestId();
  return showDialog<PreparationFormulaVariant>(
    context: context,
    builder: (_) => _VariantNameDialog(
      onSave: (name) => MobileApi.instance.preparationCreateFormulaVariant(
        productCode: productCode,
        materialId: materialId,
        name: name,
        requestId: requestId,
      ),
    ),
  );
}

Future<PreparationFormulaVariant?> showPreparationFormulaRenameDialog(
  BuildContext context, {
  required String variantId,
  required String name,
  required String productCode,
  required String materialId,
  String orderId = '',
}) =>
    showDialog<PreparationFormulaVariant>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VariantNameDialog(
        initialName: name,
        orderScoped: orderId.isNotEmpty,
        onSave: (name) => MobileApi.instance.preparationRenameFormulaVariant(
          productCode: productCode,
          materialId: materialId,
          variantId: variantId,
          orderId: orderId,
          name: name,
        ),
      ),
    );

class _VariantNameDialog extends StatefulWidget {
  const _VariantNameDialog({
    required this.onSave,
    this.initialName,
    this.orderScoped = false,
  });

  final Future<PreparationFormulaVariant> Function(String) onSave;
  final String? initialName;
  final bool orderScoped;

  @override
  State<_VariantNameDialog> createState() => _VariantNameDialogState();
}

class _VariantNameDialogState extends State<_VariantNameDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  final _scope = currentSessionReadScope();
  bool _saving = false;
  String? _error;
  String get _value =>
      _name.text.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).join(' ');
  bool get _canSave =>
      !_saving && _value.isNotEmpty && _value.runes.length <= 160 &&
      _value != widget.initialName;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_scope != currentSessionReadScope()) {
        throw const MobileApiException(
          code: 'account_changed',
          message: 'Akkaunt o‘zgargan. Sahifani qayta oching',
        );
      }
      final variant = await widget.onSave(_value);
      if (mounted) Navigator.of(context).pop(variant);
    } catch (error) {
      if (mounted) {
        setState(() => _error = preparationFormulaErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: UrduAwareText(widget.initialName == null
            ? 'Shnek variantiga nom bering'
            : 'Nomini o‘zgartirish'),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
              key: const ValueKey('preparation-variant-name'),
              controller: _name,
              autofocus: true,
              enabled: !_saving,
              maxLength: 160,
              decoration: const InputDecoration(labelText: 'Variant nomi'),
              onChanged: (_) => setState(() => _error = null),
              onFieldSubmitted: (_) => _save()),
          if (widget.initialName != null)
            UrduAwareText(widget.orderScoped
                ? 'Bu nom faqat shu buyurtma uchun saqlanadi.'
                : 'Yangi nom keyingi buyurtmalarga biriktirishda olinadi.'),
          if (_error != null)
            Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ])),
        actions: [
          TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const UrduAwareText('Bekor qilish')),
          FilledButton(
              key: ValueKey(widget.initialName == null
                  ? 'preparation-variant-create'
                  : 'preparation-variant-rename'),
              onPressed: _canSave ? _save : null,
              child: UrduAwareText(_saving ? 'Saqlanmoqda…' : 'Saqlash')),
        ],
      ));
}
