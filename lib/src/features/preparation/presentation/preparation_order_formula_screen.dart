import 'package:flutter/material.dart';

import '../../../app/app_router.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/scroll/top_refresh_scroll_physics.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../admin/presentation/widgets/admin_create_hub_sheet.dart';
import '../../gscale/presentation/gscale_mode_screen.dart';
import '../../werka/presentation/widgets/m3_picker_sheet.dart';
import '../models/preparation_models.dart';
import 'preparation_navigation.dart';
import 'preparation_formula_shares_sheet.dart';
import '../../../core/localization/urdu_aware_text.dart';

String preparationFormulaErrorMessage(Object error) {
  if (error is MobileApiException) {
    if (error.statusCode == 403)
      return 'Bu formulani boshqarish huquqingiz yo‘q';
    if (error.statusCode == 401) return 'Sessiya tugagan. Qayta kiring';
    if (error.statusCode == 400 ||
        error.statusCode == 409 ||
        error.code == 'account_changed' ||
        error.code == 'preparation_invalid_response') {
      return error.message;
    }
  }
  return 'Formulalar bilan amal bajarilmadi. Internet aloqasini tekshirib, qayta urinib ko‘ring';
}

Future<String?> showPreparationFormulaDetails(
  BuildContext context, {
  required PreparationFormula formula,
  String materialName = '',
  String? estimatedMaterialKg,
  String? screwMassKg,
  bool sharesComplete = false,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('preparation-formula-info-sheet'),
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: UrduAwareText(
                'Formula ma’lumotlari',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
            ),
            _SavedFormulaCard(
              formula: formula,
              materialName: materialName,
              estimatedMaterialKg: estimatedMaterialKg,
              screwMassKg: screwMassKg,
              sharesComplete: sharesComplete,
              deleting: false,
              onEdit: () => Navigator.of(sheetContext).pop('edit'),
              onDelete: () => Navigator.of(sheetContext).pop('delete'),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: OutlinedButton.icon(
                key: const ValueKey('preparation-formula-share-action'),
                onPressed: () => Navigator.of(sheetContext).pop('shares'),
                icon: const Icon(Icons.percent_rounded),
                label: const UrduAwareText('Shnek ulushlarini belgilash'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tayyorlov masteri uchun formula sahifasi — bitta homashyo scope'ida.
///
/// Ochilishdan oldin qaysi homashyo so'raladi (user'ga biriktirilganlar ichidan),
/// sahifa faqat shu (productCode, materialId) formulalarini ko'rsatadi va
/// saqlash ham shu scope'ga yoziladi.
class PreparationOrderFormulaScreen extends StatefulWidget {
  const PreparationOrderFormulaScreen({
    super.key,
    required this.orderId,
    required this.orderCode,
    required this.productCode,
    required this.productTitle,
    required this.materialId,
    required this.materialName,
    this.customerName,
    this.initialFormulaName,
    this.manageSavedFormula = false,
    this.variantId = '',
    this.variantName = '',
    this.variantCode = '',
    this.allowAddingFormula = false,
    this.openEditorOnLoad = false,
    this.onChanged,
  });

  final String orderId;
  final String orderCode;
  final String productCode;
  final String productTitle;
  final String materialId;
  final String materialName;
  final String? customerName;
  final String? initialFormulaName;
  final bool manageSavedFormula;
  final String variantId, variantName, variantCode;
  final bool allowAddingFormula;
  final bool openEditorOnLoad;
  final VoidCallback? onChanged;

  static Route<void> route({
    required String orderId,
    required String orderCode,
    required String productCode,
    required String productTitle,
    required String materialId,
    required String materialName,
    String? customerName,
    String? initialFormulaName,
    bool manageSavedFormula = false,
    String variantId = '',
    String variantName = '',
    String variantCode = '',
    bool allowAddingFormula = false,
    bool openEditorOnLoad = false,
    VoidCallback? onChanged,
  }) {
    return PreparationOrderFormulaRoute(
      builder: (_) => PreparationOrderFormulaScreen(
        orderId: orderId,
        orderCode: orderCode,
        productCode: productCode,
        productTitle: productTitle,
        materialId: materialId,
        materialName: materialName,
        customerName: customerName,
        initialFormulaName: initialFormulaName,
        manageSavedFormula: manageSavedFormula,
        variantId: variantId,
        variantName: variantName,
        variantCode: variantCode,
        allowAddingFormula: allowAddingFormula,
        openEditorOnLoad: openEditorOnLoad,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<PreparationOrderFormulaScreen> createState() =>
      _PreparationOrderFormulaScreenState();
}

class _FormulaRow {
  _FormulaRow({String? percent, this.additive = false})
      : percentController = TextEditingController(text: percent ?? '');
  PreparationMaterial? material;
  final TextEditingController percentController;
  final bool additive;
  void dispose() => percentController.dispose();
}

class _PreparationOrderFormulaScreenState
    extends State<PreparationOrderFormulaScreen> {
  final _scope = currentSessionReadScope();
  bool get _sameScope => _scope == currentSessionReadScope();
  late String _variantName = widget.variantName;
  String? _recipeKey;
  String get _recipeOrderId =>
      widget.manageSavedFormula || widget.variantId.isEmpty ? '' : widget.orderId;
  List<PreparationFormula> _formulas = const [];
  List<PreparationMaterial> _materials = const [];
  String? _estimatedMaterialKg;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _deleting = false;
  bool _editing = false;
  String? _editingName;
  bool _initialEditorOpened = false;
  bool _openingReceipt = false;
  final List<_FormulaRow> _rows = [];
  final _mixtureKg = TextEditingController();
  List<PreparationFormulaLine> _recipeAdditives = const [];
  List<_FormulaRow>? _additiveDraft;
  List<_FormulaRow> get _baseRows =>
      _rows.where((row) => !row.additive).toList();
  List<_FormulaRow> get _additiveRows =>
      _rows.where((row) => row.additive).toList();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    for (final row in [..._rows, ...?_additiveDraft]) {
      row.dispose();
    }
    _mixtureKg.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!_sameScope) return;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final snapshot = await MobileApi.instance.preparationSnapshot();
      final details = await MobileApi.instance.preparationFormulaDetails(
        widget.productCode,
        materialId: widget.materialId,
        savedOnly: widget.manageSavedFormula,
        variantId: widget.variantId,
        orderId: _recipeOrderId,
      );
      final estimatedKg = await _loadEstimatedMaterialKg();
      if (!mounted || !_sameScope) return;
      final materials = [...snapshot.materials]..sort((a, b) {
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return byName != 0 ? byName : a.code.compareTo(b.code);
        });
      setState(() {
        _materials = materials;
        _formulas = details.formulas;
        _variantName = details.name ?? _variantName;
        _recipeKey = details.recipeKey;
        _recipeAdditives = details.additives;
        _estimatedMaterialKg = estimatedKg;
        _mixtureKg.text = estimatedKg == null ? '' : preparationDisplay(estimatedKg);
      });
      if (!_initialEditorOpened &&
          (widget.initialFormulaName != null || widget.openEditorOnLoad)) {
        final formula = details.formulas
            .where((f) => f.name == widget.initialFormulaName)
            .firstOrNull;
        _initialEditorOpened = true;
        if (widget.initialFormulaName == null) {
          _openEditor(existing: details.formulas.firstOrNull);
        } else if (formula != null) {
          _openEditor(existing: formula);
        } else {
          setState(() => _error = 'Formula topilmadi. Ro‘yxatni yangilang');
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = preparationFormulaErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _loadEstimatedMaterialKg() async {
    if (widget.manageSavedFormula) return null;
    try {
      final materials =
          await MobileApi.instance.preparationOrderMaterials(widget.orderId);
      final kg = materials
          .where((m) =>
              m.materialId.toLowerCase() == widget.materialId.toLowerCase())
          .firstOrNull
          ?.estimatedKg;
      return kg == null ? null : preparationDecimalText(preparationDecimal(kg));
    } catch (_) {
      // Missing historical calculation inputs must not block recipe access.
      return null;
    }
  }

  Future<void> _refreshFormulas() async {
    if (!_sameScope) return;
    try {
      final details = await MobileApi.instance.preparationFormulaDetails(
        widget.productCode,
        materialId: widget.materialId,
        savedOnly: widget.manageSavedFormula,
        variantId: widget.variantId,
        orderId: _recipeOrderId,
      );
      if (mounted && _sameScope) {
        setState(() {
          _formulas = details.formulas;
          _recipeAdditives = details.additives;
          _variantName = details.name ?? _variantName;
          _recipeKey = details.recipeKey;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _editShares() async {
    if (_loading || _saving || _deleting || _formulas.isEmpty || !_sameScope) return;
    final formulas = await showPreparationFormulaSharesEditor(context,
      productCode: widget.productCode, materialId: widget.materialId,
      materialName: widget.materialName, formulas: _formulas,
      savedOnly: widget.manageSavedFormula,
      variantId: widget.variantId,
      orderId: _recipeOrderId,
    );
    if (mounted && _sameScope && formulas != null) {
      widget.onChanged?.call();
      setState(() => _formulas = formulas);
      if (_recipeOrderId.isNotEmpty) await _refreshFormulas();
    }
  }

  Future<void> _startProduction() async {
    if (_loading || _saving || _deleting || _openingReceipt || !_sameScope ||
        widget.manageSavedFormula ||
        !AppRouter.canOpenRoute(AppRoutes.gscaleMode) ||
        widget.orderId.trim().isEmpty || widget.materialId.trim().isEmpty) {
      return;
    }
    setState(() => _openingReceipt = true);
    try {
      if (_recipeOrderId.isNotEmpty) {
        final selected = await MobileApi.instance.preparationSelectFormulaVariant(
          productCode: widget.productCode,
          materialId: widget.materialId,
          variantId: widget.variantId,
          orderId: _recipeOrderId,
          recipeKey: _recipeKey,
        );
        if (!mounted || !_sameScope) return;
        setState(() => _variantName = selected.name);
      }
      await Navigator.of(context).pushNamed(
        AppRoutes.gscaleMode,
        arguments: GScaleModeArgs(
          order: PreparationOrder.fromJson({
            'id': widget.orderId,
            'code': widget.orderCode,
            'title': widget.productTitle,
            'order_kg': '0',
            'saved': false,
          }),
          materialId: widget.materialId,
          materialName: widget.materialName,
          formulaVariantId: widget.variantId,
          freshForm: true,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(preparationFormulaErrorMessage(error))),
      );
      if (error is MobileApiException && error.statusCode == 409) {
        await _refreshFormulas();
      }
    } finally {
      if (mounted) setState(() => _openingReceipt = false);
    }
  }

  /// Keyingi bo'sh harfli nom: A, B, ... Z, AA, AB, ...
  /// Formula nomini tizim avtomatik beradi — qo'lda kiritilmaydi.
  String _nextAutoName() {
    final used = {
      for (final f in _formulas) f.name.trim().toUpperCase(),
    };
    var i = 0;
    while (true) {
      final candidate = _lettersFor(i);
      if (!used.contains(candidate)) return candidate;
      i++;
    }
  }

  String _lettersFor(int index) {
    var result = '';
    var n = index;
    do {
      result = String.fromCharCode(65 + (n % 26)) + result;
      n = n ~/ 26 - 1;
    } while (n >= 0);
    return result;
  }

  void _openEditor({PreparationFormula? existing}) {
    setState(() {
      _editing = true;
      _editingName = existing?.name;
      final saved = existing?.lines ?? const <PreparationFormulaLine>[];
      if (saved.isEmpty) {
        if (_rows.isEmpty) _rows.add(_FormulaRow());
      } else {
        for (final row in _rows) {
          row.dispose();
        }
        _rows.clear();
        // Saqlangan qatorlar muharrirga yuklanadi (alifbo tartibida,
        // API shunday qaytaradi). Yangi seriya eskilar ustiga qo'shiladi.
        _rows.addAll(saved.map(_formulaRow));
      }
    });
  }

  _FormulaRow _formulaRow(PreparationFormulaLine line, {bool additive = false}) {
    final material = _materials
        .where((m) => m.code.trim() == line.itemCode.trim())
        .firstOrNull;
    return _FormulaRow(
      percent: preparationDisplay(line.percent),
      additive: additive || line.additive,
    )..material = material ??
        PreparationMaterial.fromJson({
          'item_code': line.itemCode,
          'name': line.name,
          'balances': const [],
        });
  }

  void _closeEditor() {
    setState(() {
      _editing = false;
      _editingName = null;
      for (final row in _rows) {
        row.dispose();
      }
      _rows.clear();
    });
  }

  Future<void> _pickSeriya(_FormulaRow row) async {
    final picked = await showModalBottomSheet<PreparationMaterial>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (sheetContext) => M3AsyncPickerSheet<PreparationMaterial>(
        title: 'Seriyo tanlang',
        hintText: 'Qidirish',
        pageSize: 50,
        loadPage: (query, offset, limit) async => _materials
            .where((m) => m.canReceive)
            .where((m) => '${m.name} ${m.code}'
                .toLowerCase()
                .contains(query.trim().toLowerCase()))
            .skip(offset)
            .take(limit)
            .toList(),
        itemTitle: (m) => m.name,
        // Ichki PREP- kodlar ko'rsatilmaydi — nom noyob va yetarli.
        itemSubtitle: (_) => '',
        onSelected: (m) => Navigator.of(sheetContext).pop(m),
      ),
    );
    if (picked != null && mounted && _sameScope &&
        (_rows.contains(row) || (_additiveDraft?.contains(row) ?? false))) {
      setState(() => row.material = picked);
    }
  }

  BigInt? _parsePercent(_FormulaRow row) {
    try {
      final pct = preparationDecimal(row.percentController.text);
      if (pct > BigInt.from(100000000)) return null;
      return pct;
    } on FormatException {
      return null;
    }
  }

  /// Hamma pars bo'lganda jami foiz (mikro-foizda), aks holda null.
  BigInt? _totalPercent(List<_FormulaRow> rows) {
    var sum = BigInt.zero;
    for (final row in rows) {
      final pct = _parsePercent(row);
      if (pct == null) return null;
      sum += pct;
    }
    return sum;
  }

  String? _rowError(List<_FormulaRow> rows, String label) {
    final seen = <String>{};
    for (final (index, row) in rows.indexed) {
      final material = row.material;
      if (material == null || material.code.trim().isEmpty) {
        return '${index + 1}-${label}da seriyo tanlanmagan';
      }
      if (!seen.add(material.code.trim())) {
        final name = material.name.trim();
        final series = name.isEmpty ? 'Bu seriyo' : '«$name»';
        return '$series takrorlangan — har bir seriyo 1 marta bo‘lishi kerak';
      }
      if (_parsePercent(row) == null) {
        return '${index + 1}-$label foizini to‘g‘ri kiriting (0–100, masalan 2)';
      }
    }
    return null;
  }

  String? get _editorError {
    final base = _baseRows;
    final rowError = _rowError(base, 'seriyo') ??
        _additiveError(_additiveRows);
    if (rowError != null) return rowError;
    final total = _totalPercent(base);
    if (total == null) return null;
    final hundred = BigInt.from(100000000);
    final display = preparationDisplay(preparationDecimalText(total));
    if (total > hundred) {
      return 'Jami foiz 100 dan oshib ketdi (hozir $display%). Kamaytiring.';
    }
    if (total != hundred) {
      return 'Jami foiz 100% bo‘lishi kerak (hozir $display%). Saqlash uchun to‘ldiring.';
    }
    return null;
  }

  List<PreparationFormulaLine> _linesFor(List<_FormulaRow> rows) => [
    for (final row in rows)
      PreparationFormulaLine(
        itemCode: row.material!.code.trim(),
        name: row.material!.name.trim(),
        percent: preparationDecimalText(preparationDecimal(row.percentController.text)),
        additive: row.additive,
      ),
  ];

  bool get _canSave {
    if (_rows.isEmpty || _saving) return false;
    return _editorError == null;
  }

  void _removeRow(_FormulaRow row) {
    setState(() => _rows.remove(row));
    row.dispose();
  }

  String? _additiveError(List<_FormulaRow> rows) {
    final error = _rowError(rows, 'qo‘shimcha');
    if (error != null) return error;
    if (_totalPercent(rows)! >= BigInt.from(100000000)) {
      return 'Qo‘shimchalar jami 100% dan kichik bo‘lishi kerak';
    }
    return null;
  }

  void _closeAdditiveEditor() {
    final draft = _additiveDraft;
    setState(() => _additiveDraft = null);
    for (final row in draft ?? const <_FormulaRow>[]) {
      row.dispose();
    }
  }

  Future<void> _saveRecipeAdditives(List<_FormulaRow> draft) async {
    if (_saving || !_sameScope || _additiveError(draft) != null) return;
    setState(() => _saving = true);
    try {
      final saved = await MobileApi.instance.preparationUpdateRecipeAdditives(
        productCode: widget.productCode,
        materialId: widget.materialId,
        variantId: widget.variantId,
        orderId: _recipeOrderId,
        additives: _linesFor(draft),
      );
      if (!mounted || !_sameScope) return;
      setState(() => _recipeAdditives = saved);
      _closeAdditiveEditor();
      widget.onChanged?.call();
      // An order selection uses a revision key that includes the additives.
      if (_recipeOrderId.isNotEmpty) await _refreshFormulas();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: UrduAwareText('Qo‘shimchalar saqlandi')),
      );
    } catch (error) {
      if (mounted && _sameScope) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  ({String baseKg, List<String> additiveKg, Map<String, String> screwKg})?
      _recipeMasses(List<PreparationFormulaLine> additives) {
    if (additives.isEmpty || _mixtureKg.text.trim().isEmpty) return null;
    try {
      return preparationRecipeMasses(_mixtureKg.text, additives, _formulas);
    } on FormatException {
      return null;
    }
  }

  Widget _buildAdditiveCard(
    BuildContext context, {
    ({String baseKg, List<String> additiveKg, Map<String, String> screwKg})?
        savedMasses,
  }) {
    final draft = _additiveDraft;
    final error = draft == null ? null : _additiveError(draft);
    final additives = draft == null
        ? _recipeAdditives
        : (error == null ? _linesFor(draft) : const <PreparationFormulaLine>[]);
    final masses = draft == null ? savedMasses : _recipeMasses(additives);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showMixture = additives.isNotEmpty ||
        (draft?.any((row) => row.material != null) ?? false);
    const buttonShape = StadiumBorder();

    return Card(
      key: const ValueKey('preparation-recipe-additives'),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      elevation: 0,
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: UrduAwareText(
                    'Qo‘shimchalar',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (draft == null)
                  TextButton(
                    key: const ValueKey('preparation-recipe-additives-edit'),
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _additiveDraft = _recipeAdditives.isEmpty
                                  ? [_FormulaRow(additive: true)]
                                  : _recipeAdditives
                                      .map((line) => _formulaRow(line, additive: true))
                                      .toList();
                            }),
                    child: UrduAwareText(
                      _recipeAdditives.isEmpty ? 'Qo‘shish' : 'Tahrirlash',
                    ),
                  ),
              ],
            ),
            if (draft != null || additives.isNotEmpty) ...[
              const SizedBox(height: 4),
              UrduAwareText(
                'Foiz butun tayyor aralashma massasidan olinadi.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (draft != null) ...[
              for (final (index, row) in draft.indexed) ...[
                const SizedBox(height: 12),
                _FormulaRowCard(
                  index: index,
                  row: row,
                  saving: _saving,
                  inset: true,
                  onPick: () => _pickSeriya(row),
                  onChanged: (_) => setState(() {}),
                  onRemove: () {
                    setState(() => draft.remove(row));
                    row.dispose();
                  },
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('preparation-formula-add-additive'),
                style: OutlinedButton.styleFrom(shape: buttonShape),
                onPressed: _saving || draft.length >= 100
                    ? null
                    : () => setState(() => draft.add(_FormulaRow(additive: true))),
                icon: const Icon(Icons.add_rounded),
                label: const UrduAwareText('Qo‘shimcha qo‘shish'),
              ),
              if (error != null &&
                  draft.every((row) => row.material != null &&
                      row.percentController.text.trim().isNotEmpty)) ...[
                const SizedBox(height: 8),
                _FormulaEditorError(message: error),
              ],
            ],
            if (showMixture) ...[
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('preparation-formula-mixture-kg'),
                controller: _mixtureKg,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: localizeUrduUiText('Tayyor aralashma (kg)'),
                  errorText: error == null && _mixtureKg.text.trim().isNotEmpty &&
                          additives.isNotEmpty && masses == null
                      ? localizeUrduUiText('Massani kg da to‘g‘ri kiriting')
                      : null,
                ),
              ),
              for (final (index, line) in additives.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: UrduAwareText(
                    '${line.name.isEmpty ? line.itemCode : line.name}'
                    ' · ${preparationDisplay(line.percent)}%'
                    '${masses == null ? '' : ' · ${preparationDisplay(masses.additiveKg[index])} kg'}',
                  ),
                ),
              if (masses != null) ...[
                const Divider(),
                UrduAwareText(
                  'Shneklarga qoladi · ${preparationDisplay(masses.baseKg)} kg',
                  style: theme.textTheme.titleSmall,
                ),
                for (final entry in masses.screwKg.entries)
                  UrduAwareText('Shnek ${entry.key} · ${preparationDisplay(entry.value)} kg'),
              ],
            ],
            if (draft != null) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(shape: buttonShape),
                      onPressed: _saving ? null : _closeAdditiveEditor,
                      child: const UrduAwareText('Bekor qilish'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('preparation-recipe-additives-save'),
                      style: FilledButton.styleFrom(shape: buttonShape),
                      onPressed: _saving || error != null
                          ? null
                          : () => _saveRecipeAdditives(draft),
                      child: const UrduAwareText('Saqlash'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_canSave || _saving || !_sameScope) return;
    setState(() => _saving = true);
    try {
      final lines = _linesFor([..._baseRows, ..._additiveRows])
          .map((line) => line.toJson()).toList();
      final name = _editingName ?? _nextAutoName();
      await MobileApi.instance.preparationUpsertFormula(
        widget.productCode,
        lines,
        name: name,
        materialId: widget.materialId,
        savedOnly: widget.manageSavedFormula &&
            (_editingName != null || !widget.allowAddingFormula),
        variantId: widget.variantId,
        orderId: _recipeOrderId,
      );
      if (_sameScope) widget.onChanged?.call();
      if (!mounted) return;
      setState(() => _saving = false);
      _closeEditor();
      await _refreshFormulas();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: UrduAwareText('Formula saqlandi')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _deleteFormula(PreparationFormula formula) async {
    if (_deleting) return;
    final confirmed = await showM3ConfirmDialog(
          context: context,
          title: 'Formulani o‘chirish',
          message: '«${formula.name}» formulasi o‘chirilsinmi?',
          cancelLabel: 'Bekor qilish',
          confirmLabel: 'O‘chirish',
          destructive: true,
        ) ??
        false;
    if (!confirmed || !mounted || !_sameScope) return;
    setState(() => _deleting = true);
    try {
      await MobileApi.instance.preparationDeleteFormula(
        widget.productCode,
        formula.name,
        materialId: widget.materialId,
        savedOnly: widget.manageSavedFormula,
        variantId: widget.variantId,
        orderId: _recipeOrderId,
      );
      if (_sameScope) widget.onChanged?.call();
      if (!mounted) return;
      setState(() => _deleting = false);
      await _refreshFormulas();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: UrduAwareText('Formula o‘chirildi')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(preparationFormulaErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _viewFormula(PreparationFormula formula) async {
    if (_loading || _saving || _deleting) return;
    final action = await showPreparationFormulaDetails(
      context,
      formula: formula,
      materialName: widget.materialName,
      estimatedMaterialKg: _recipeAdditives.isEmpty ? _estimatedMaterialKg : null,
      screwMassKg: _recipeMasses(_recipeAdditives)?.screwKg[formula.name],
      sharesComplete: preparationFormulaSharesComplete(_formulas),
    );
    if (!mounted) return;
    if (action == 'shares') {
      await _editShares();
    } else if (action == 'edit') {
      _openEditor(existing: formula);
    } else if (action == 'delete') {
      await _deleteFormula(formula);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final baseRows = _baseRows;
    final additiveRows = _additiveRows;
    final savedMasses = _recipeMasses(_recipeAdditives);
    final customer = widget.customerName?.trim() ?? '';
    final subtitle = customer.isEmpty
        ? widget.productTitle
        : widget.productTitle.isEmpty
            ? customer
            : '$customer • ${widget.productTitle}';
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    final materialLabel = widget.materialName.trim().isEmpty
        ? widget.materialId.trim()
        : widget.materialName.trim();
    final subtitleParts = [
      materialLabel,
      widget.variantCode.trim(),
      widget.orderCode.trim(),
    ].where((part) => part.isNotEmpty).join(' • ');

    return AppShell(
      title: _variantName.isEmpty ? 'Formulalar' : _variantName,
      subtitle: subtitleParts,
      nativeTopBar: true,
      nativeTitleTextStyle: AppTheme.werkaNativeAppBarTitleStyle(context),
      contentPadding: EdgeInsets.zero,
      bottom: PreparationDock(
        showPrimaryFab: !widget.manageSavedFormula || widget.allowAddingFormula,
        primaryFabActions: [
          if (!widget.manageSavedFormula &&
              AppRouter.canOpenRoute(AppRoutes.gscaleMode))
            AdminFabMenuAction(
              title: 'Ishlab chiqarishni boshlash',
              icon: Icons.play_arrow_rounded,
              enabled: !_loading && !_saving && !_deleting && !_openingReceipt,
              onTap: _startProduction,
            ),
          AdminFabMenuAction(
            title: widget.manageSavedFormula
                ? 'Ichki formula qo‘shish'
                : 'Shnek formula qo‘shish',
            icon: Icons.functions_rounded,
            onTap: _openEditor,
          ),
        ],
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : AppRefreshIndicator(
              onRefresh: _reload,
              allowRefreshOnShortContent: true,
              child: ListView(
                physics: const TopRefreshScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomPadding),
                children: [
                  const SizedBox(height: 4),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: scheme.errorContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _error!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Card(
                      margin: EdgeInsets.zero,
                      color: scheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UrduAwareText(
                              widget.manageSavedFormula && widget.variantCode.isNotEmpty
                                  ? 'Formula kodi: ${widget.variantCode}'
                                  : '${widget.manageSavedFormula ? 'Komplekt kodi' : 'Buyurtma kodi'}: ${widget.orderCode.isEmpty ? '-' : widget.orderCode}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (!widget.manageSavedFormula) ...[
                              const SizedBox(height: 8),
                              UrduAwareText(
                                _estimatedMaterialKg == null
                                    ? 'Taxminiy kg hisobi hozir mavjud emas'
                                    : '${widget.materialName}: ≈ ${preparationEstimatedKgDisplay(_estimatedMaterialKg!)} kg (taxminiy)',
                                key: const ValueKey(
                                    'preparation-material-estimate'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (widget.variantId.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildAdditiveCard(context, savedMasses: savedMasses),
                  ],
                  if (_editing) ...[
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        color: scheme.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.functions_rounded,
                                      color: scheme.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: UrduAwareText(
                                      _editingName == null
                                          ? 'Yangi formula'
                                          : '«$_editingName»',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Bekor qilish',
                                    onPressed: _saving ? null : _closeEditor,
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                                ],
                              ),
                              if (_editingName == null) ...[
                                const SizedBox(height: 12),
                                _FormulaNameBanner(
                                  name: _nextAutoName(),
                                  auto: true,
                                ),
                              ],
                              const SizedBox(height: 12),
                              for (final (i, row) in baseRows.indexed) ...[
                                if (i > 0) const SizedBox(height: 12),
                                _FormulaRowCard(
                                  index: i,
                                  row: row,
                                  saving: _saving,
                                  onPick: () => _pickSeriya(row),
                                  onChanged: (_) => setState(() {}),
                                  onRemove: baseRows.length <= 1
                                      ? null
                                      : () => _removeRow(row),
                                ),
                                if (baseRows.length > 1) ...[
                                  const SizedBox(height: 8),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.5),
                                  ),
                                ],
                              ],
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                key: const ValueKey(
                                    'preparation-formula-add-seriya'),
                                style: FilledButton.styleFrom(
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: _saving
                                    ? null
                                    : () => setState(
                                        () => _rows.add(_FormulaRow())),
                                icon: const Icon(Icons.add_rounded),
                                label: const UrduAwareText('Seriyo qo‘shish'),
                              ),
                              const SizedBox(height: 8),
                              _FormulaTotalBar(total: _totalPercent(baseRows)),
                              if (additiveRows.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                const UrduAwareText('Shnekka avval kiritilgan qo‘shimchalar'),
                                for (final (index, row) in additiveRows.indexed)
                                  _FormulaRowCard(
                                    index: index,
                                    row: row,
                                    saving: _saving,
                                    onPick: () => _pickSeriya(row),
                                    onChanged: (_) => setState(() {}),
                                    onRemove: () => _removeRow(row),
                                  ),
                              ],
                              if (_editorError != null) ...[
                                const SizedBox(height: 8),
                                _FormulaEditorError(message: _editorError!),
                              ],
                              const SizedBox(height: 8),
                              FilledButton(
                                key: const ValueKey('preparation-formula-save'),
                                style: FilledButton.styleFrom(
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: _canSave ? _save : null,
                                child: UrduAwareText(
                                    _saving ? 'Saqlanmoqda…' : 'Saqlash'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_formulas.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        color: scheme.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: ListTile(
                          key: const ValueKey('preparation-screw-shares-action'),
                          leading: Icon(Icons.percent_rounded, color: scheme.primary),
                          title: UrduAwareText(
                            'Shnek ulushlari',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: UrduAwareText(
                            preparationFormulaSharesComplete(_formulas)
                                ? 'Jami: 100% • bitta umumiy tarkib'
                                : 'Jami 100% qilib belgilang — kg shundan keyin hisoblanadi',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: _saving || _deleting ? null : _editShares,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: UrduAwareText(
                      '${widget.variantName.isEmpty ? 'Saqlangan formulalar' : 'Ichki formulalar'} (${_formulas.length})',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_formulas.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Card(
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: UrduAwareText(
                            widget.manageSavedFormula && !widget.allowAddingFormula
                                ? 'Bu formulada ichki tarkib yo‘q.'
                                : 'Hali formula yo‘q. FAB orqali formula qo‘shing.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    for (var f = 0; f < _formulas.length; f++) ...[
                      if (f > 0) const SizedBox(height: 12),
                      _SavedFormulaCard(
                        formula: _formulas[f],
                        estimatedMaterialKg: _recipeAdditives.isEmpty ? _estimatedMaterialKg : null,
                        screwMassKg: savedMasses?.screwKg[_formulas[f].name],
                        sharesComplete: preparationFormulaSharesComplete(_formulas),
                        deleting: _deleting,
                        onView: () => _viewFormula(_formulas[f]),
                        onEdit: () => _openEditor(existing: _formulas[f]),
                        onDelete: () => _deleteFormula(_formulas[f]),
                      ),
                    ],
                ],
              ),
            ),
    );
  }
}

/// Formula nomi banneri. Yangi formulada nom avtomatik (A, B, C...),
/// tahrirlashda — card kaliti sifatida o'zgarmas.
class _FormulaNameBanner extends StatelessWidget {
  const _FormulaNameBanner({required this.name, this.auto = false});
  final String name;
  final bool auto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(
              Icons.label_outline_rounded,
              size: 20,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UrduAwareText(
                    'Formula: $name',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (auto)
                    UrduAwareText(
                      'Nom avtomatik beriladi',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Saqlangan bitta formula cardi: nomi yozilgan sarlavha + seriyalar.
/// Cardlar nom bo'yicha alifboda (API shunday qaytaradi).
class _SavedFormulaCard extends StatelessWidget {
  const _SavedFormulaCard({
    required this.formula,
    required this.deleting,
    required this.onEdit,
    required this.onDelete,
    this.onView,
    this.materialName = '',
    this.estimatedMaterialKg,
    this.screwMassKg,
    this.sharesComplete = false,
  });
  final PreparationFormula formula;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onView;
  final String materialName;
  final String? estimatedMaterialKg, screwMassKg;
  final bool sharesComplete;

  String? get _mixtureMass {
    if (screwMassKg != null) return screwMassKg;
    if (!sharesComplete || estimatedMaterialKg == null || formula.sharePercent == null) return null;
    try {
      return preparationRequiredKg(estimatedMaterialKg!, formula.sharePercent!);
    } on FormatException { return null; }
  }

  String? _lineKg(PreparationFormulaLine line, String? adjustedMass) {
    if (adjustedMass != null) return _massDisplay(adjustedMass);
    if (!sharesComplete || estimatedMaterialKg == null || formula.sharePercent == null) return null;
    try {
      return preparationEstimatedKgDisplay(preparationScrewLineKg(
              estimatedMaterialKg!, formula.sharePercent!, line.percent));
    } on FormatException {
      return null;
    }
  }

  String _massDisplay(String mass) => preparationDecimal(mass, allowZero: true) == BigInt.zero
      ? '0'
      : preparationEstimatedKgDisplay(mass);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasAdditives = formula.lines.any((line) => line.additive);
    final mixtureMass = _mixtureMass;
    final screwKg = mixtureMass == null ? null : _massDisplay(mixtureMass);
    final needsAdjustment = hasAdditives || screwMassKg != null;
    List<String>? adjustedMasses;
    if (needsAdjustment && mixtureMass != null) {
      try {
        adjustedMasses = preparationFormulaLineMasses(mixtureMass, formula.lines);
      } on FormatException {
        // Keep the saved percentages visible if historical data cannot be calculated.
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: ValueKey('preparation-formula-card-${formula.name}'),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              onTap: deleting ? null : onView,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.functions_rounded,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            materialName.isEmpty
                                ? formula.name
                                : '$materialName • ${formula.name}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          UrduAwareText(
                            '${formula.lines.length} ta seriyo',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          UrduAwareText(
                            formula.sharePercent == null
                                ? 'Shnek ulushi belgilanmagan'
                                : 'Shnek ulushi: ${preparationDisplay(formula.sharePercent!)}%${screwKg == null ? '' : ' • ≈ $screwKg kg'}',
                            style: theme.textTheme.bodySmall?.copyWith(color: scheme.primary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: ValueKey('preparation-formula-edit-${formula.name}'),
                      tooltip: 'Tahrirlash',
                      onPressed: deleting ? null : onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'O‘chirish',
                      onPressed: deleting ? null : onDelete,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: scheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            for (final (index, line) in formula.lines.indexed) ...[
              if (hasAdditives &&
                  (index == 0 || line.additive != formula.lines[index - 1].additive))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: UrduAwareText(
                    line.additive
                        ? 'Qo‘shimcha · shnek aralashmasidan'
                        : 'Asosiy seriyo nisbati',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ListTile(
                key: ValueKey(
                    'preparation-formula-${line.additive ? 'additive' : 'line'}-${formula.name}-${line.itemCode}'),
                leading: CircleAvatar(
                  child: UrduAwareText('${index + 1}'),
                ),
                title: Text(
                  line.name.isEmpty ? line.itemCode : line.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    UrduAwareText(
                      '${preparationDisplay(line.percent)}%',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if ((!needsAdjustment || adjustedMasses != null
                        ? _lineKg(line, adjustedMasses?[index])
                        : null) case final kg?)
                      UrduAwareText(
                        '≈ $kg kg',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Jami foiz indikatori — Saqlash tugmasi tepasida doim ko'rinadi.
class _FormulaTotalBar extends StatelessWidget {
  const _FormulaTotalBar({required this.total});
  final BigInt? total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ok = total == BigInt.from(100000000);
    final text = total == null
        ? 'Jami: —'
        : 'Jami: ${preparationDisplay(preparationDecimalText(total!))}%';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ok
            ? Colors.green.withValues(alpha: 0.12)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(
              ok ? Icons.check_circle_rounded : Icons.pie_chart_outline_rounded,
              size: 20,
              color: ok ? Colors.green : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: ok ? Colors.green : scheme.onSurface,
                ),
              ),
            ),
            UrduAwareText(
              '100% shart',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Validatsiya xatosi — fieldlar tagida emas, Saqlash tugmasi tepasida.
class _FormulaEditorError extends StatelessWidget {
  const _FormulaEditorError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      key: const ValueKey('preparation-formula-error'),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: scheme.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormulaRowCard extends StatelessWidget {
  const _FormulaRowCard({
    required this.index,
    required this.row,
    required this.saving,
    required this.onPick,
    required this.onChanged,
    required this.onRemove,
    this.inset = false,
  });

  final int index;
  final _FormulaRow row;
  final bool saving;
  final VoidCallback onPick;
  final ValueChanged<String> onChanged;
  final VoidCallback? onRemove;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final material = row.material;
    final keyPrefix =
        row.additive ? 'preparation-formula-additive' : 'preparation-formula';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: inset ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: inset
            ? const EdgeInsets.fromLTRB(12, 4, 12, 12)
            : const EdgeInsets.fromLTRB(0, 8, 0, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: UrduAwareText(
                    row.additive ? '${index + 1}-qo‘shimcha' : '${index + 1}-seriyo',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Olib tashlash',
                    onPressed: saving ? null : onRemove,
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: ValueKey('$keyPrefix-pick-$index'),
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: saving ? null : onPick,
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(
                material == null
                    ? 'Seriyo tanlang'
                    : material.name.isEmpty
                        ? material.code
                        : material.name,
              ),
            ),
            if (material != null) ...[
              const SizedBox(height: 8),
              TextField(
                key: ValueKey('$keyPrefix-percent-$index'),
                controller: row.percentController,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: onChanged,
                decoration: InputDecoration(
                  labelText: localizeUrduUiText(
                    row.additive ? 'Tayyor aralashmadan (%)' : 'Foiz (%)',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Barcha sahifalar bilan bir xil kirish/chiqish animatsiyasi.
/// [AppRoutes] dagi `_AppMaterialPageRoute` bilan 1:1
/// ([AppMotion.pageEnter]/[AppMotion.pageExit]).
class PreparationOrderFormulaRoute<T> extends MaterialPageRoute<T> {
  PreparationOrderFormulaRoute({
    required super.builder,
    super.settings,
  });

  @override
  Duration get transitionDuration => AppMotion.pageEnter;

  @override
  Duration get reverseTransitionDuration => AppMotion.pageExit;
}
