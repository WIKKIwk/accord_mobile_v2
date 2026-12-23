import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../logic/preparation_cutting.dart';
import '../models/preparation_cutting_work.dart';
import '../models/preparation_models.dart';
import 'preparation_cutting_job_sheet.dart';
import 'widgets/preparation_cut_layout.dart';
import 'widgets/preparation_cutting_formula_picker.dart';
import 'widgets/preparation_cutting_order_summary.dart';

class PreparationCuttingEditScreen extends StatefulWidget {
  const PreparationCuttingEditScreen({
    super.key,
    required this.source,
    this.framesOnly = false,
  });

  final PreparationCuttingJob source;
  final bool framesOnly;

  @override
  State<PreparationCuttingEditScreen> createState() =>
      _PreparationCuttingEditScreenState();
}

class _PreparationCuttingEditScreenState
    extends State<PreparationCuttingEditScreen> {
  final _scope = currentSessionReadScope();
  final _api = MobileApi.instance;
  late String _materialId, _micron, _parentMetres;
  late final Map<String, _EditOrder> _orders;
  late final List<_EditVariant> _variants;
  List<PreparationResponsibility>? _materials;
  List<String> _warehouses = const [];
  String? _warehouse;
  Map<String, dynamic>? _settings;
  PreparationCuttingFormulaChoice? _formula;
  String? _loadError, _saveError;
  bool _saving = false;

  bool get _current => mounted && _scope == currentSessionReadScope();
  bool get _mixedMaterials => widget.source.plan.mixedMaterials;
  int? get _micronValue => int.tryParse(_micron.trim());
  double? get _parentLength => _positiveNumber(_parentMetres);
  PreparationCuttingFormula? get _savedFormula =>
      _materialId == widget.source.plan.materialId
          ? widget.source.plan.formula
          : null;

  @override
  void initState() {
    super.initState();
    final plan = widget.source.plan;
    _materialId = plan.materialId;
    _warehouse = plan.warehouse;
    _micron = '${plan.micron}';
    _parentMetres = _editNumber(plan.parentMetres);
    _orders = {
      for (final order in plan.orders)
        order.id: _EditOrder(order.label, order.width, '${order.lanes}'),
    };
    _variants = [
      for (final variant in plan.variants)
        _EditVariant(
          hadavoy: variant.hadavoy,
          orderId: variant.orderId,
          laneIndex: variant.laneIndex,
          width: _editNumber(variant.width),
          lanes: '${variant.lanes}',
          metres: _editNumber(variant.metresPerLane),
        ),
    ];
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final (snapshot, settings) = await (
        _api.preparationSnapshot(),
        _api.preparationApparatusSettings()
      ).wait;
      if (!_current) return;
      setState(() {
        _settings = settings;
        _materials = snapshot.responsibilities;
        _warehouses = snapshot.assignedWarehouses;
        if (!widget.framesOnly && !_warehouses.contains(_warehouse)) {
          _warehouse = _warehouses.length == 1 ? _warehouses.single : null;
        }
      });
    } catch (_) {
      if (_current) {
        setState(
            () => _loadError = 'Xomashyo yoki apparat sozlamalari yuklanmadi.');
      }
    }
  }

  String _orderLabel(PreparationOrderListRow row) => [
        row.orderNumber.isEmpty ? row.code : row.orderNumber,
        row.title
      ].where((part) => part.isNotEmpty).join(' · ');

  Future<void> _addOrder() async {
    final micron = _micronValue;
    final material = _materialId;
    if (material.isEmpty || micron == null || micron < 1) return;

    final cursors = <(String, int), String?>{};
    final chosen = await showModalBottomSheet<PreparationOrderListRow>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: kM3PickerSheetAnimation,
      builder: (sheetContext) => M3AsyncPickerSheet<PreparationOrderListRow>(
        title: 'Buyurtma qo‘shish',
        hintText: 'Buyurtma raqami yoki nomini qidiring',
        pageSize: 30,
        loadPage: (query, offset, limit) async {
          final cursor = cursors[(query, offset)];
          if (offset > 0 && cursor == null) return [];
          final window = await _api.preparationOrders(
            materialId: _mixedMaterials ? null : material,
            micron: micron,
            search: query,
            limit: limit,
            cursor: cursor,
          );
          cursors[(query, offset + window.rows.length)] = window.nextCursor;
          return window.rows;
        },
        itemKey: (row) => row.id,
        itemTitle: _orderLabel,
        itemSubtitle: (row) => row.cuttingWidthMm == null
            ? 'Bichim eni kiritilmagan'
            : '${preparationCuttingNumber(row.cuttingWidthMm!)} mm',
        onSelected: (row) => Navigator.of(sheetContext).pop(row),
      ),
    );
    if (!_current || chosen == null) return;
    final width = chosen.cuttingWidthMm;
    if (width == null || chosen.cuttingLengthM == null) {
      setState(
          () => _saveError = 'Buyurtma uchun en yoki metraj kiritilmagan.');
      return;
    }
    setState(() {
      _orders.putIfAbsent(
          chosen.id,
          () => _EditOrder(_orderLabel(chosen), width, '1',
              availableMetres: chosen.cuttingLengthM));
      _saveError = null;
    });
  }

  Future<void> _pickFormula() async {
    final formula = await showPreparationCuttingFormulaPicker(
      context: context,
      materialId: _mixedMaterials ? null : _materialId,
      assignedMaterialIds: _materials?.map((material) => material.materialId) ??
          const [],
      current: () => _current,
    );
    if (_current && formula != null) {
      _change(() {
        _formula = formula;
        if (_mixedMaterials) _materialId = formula.materialId;
      });
    }
  }

  void _change(VoidCallback update) {
    setState(() {
      update();
      _saveError = null;
    });
  }

  ({CuttingRun? run, String? error}) _calculate() {
    final materialIsAssigned =
        _materials?.any((material) => material.materialId == _materialId) ??
            false;
    if (!materialIsAssigned) {
      return (run: null, error: 'Biriktirilgan xomashyoni tanlang.');
    }
    final micron = _micronValue;
    final parent = _parentLength;
    if (micron == null || micron < 1 || parent == null) {
      return (run: null, error: 'Mikron va metrajni to‘g‘ri kiriting.');
    }
    final limits = CuttingLimits.fromSettings(_settings, micron);
    if (limits == null) return (run: null, error: 'Apparat enini sozlang.');
    final lanes = <String, int>{};
    var width = limits.extra;
    if (_orders.isEmpty) {
      return (run: null, error: 'Kamida bitta buyurtma qo‘shing.');
    }
    for (final entry in _orders.entries) {
      final count = int.tryParse(entry.value.lanes);
      if (count == null || count < 1) {
        return (
          run: null,
          error: 'Har bir buyurtma uchun kadr sonini kiriting.'
        );
      }
      lanes[entry.key] = count;
      width += entry.value.width * count;
    }

    final usedOrders = <String, Set<int?>>{};
    final variants = <CuttingVariant>[];
    for (final variant in _variants) {
      final orderId = variant.orderId;
      if (orderId == null) {
        final variantWidth = _positiveNumber(variant.width);
        final count = int.tryParse(variant.lanes);
        if (variantWidth == null || count == null || count < 1) {
          return (run: null, error: 'Variant eni va kadr sonini kiriting.');
        }
        if (variant.hadavoy) {
          final length = _positiveNumber(variant.metres);
          if (length == null || length > parent) {
            return (run: null, error: 'Hadavoy metraji keng rulon metrajidan oshmasin.');
          }
          variants.add(CuttingVariant.hadavoy(variantWidth, length));
        } else {
          variants.add(CuttingVariant(variantWidth, count, parent));
        }
        width += variantWidth * count;
        continue;
      }
      final metres = _positiveNumber(variant.metres);
      final index = variant.laneIndex;
      final used = usedOrders.putIfAbsent(orderId, () => {});
      if (metres == null || metres >= parent ||
          (index == null ? used.isNotEmpty : index >= lanes[orderId]! || used.contains(null)) ||
          !used.add(index)) {
        return (
          run: null,
          error:
              'Buyurtma varianti takrorlanmasin. Variant metraji rulon metrajidan kichik bo‘lsin.'
        );
      }
      variants.add(CuttingVariant(
          _orders[orderId]!.width, index == null ? lanes[orderId]! : 1, metres,
          orderId: orderId, laneIndex: index));
    }

    final run = CuttingRun(lanes, width, parent, manualCut: widget.source.plan.manualCut,
        laneOrder: widget.source.plan.laneOrder,
        variants: variants, rollLimit: limits.rollLimit);
    if ((run.manualCut || run.hadavoy.isNotEmpty) &&
        run.hadavoy.every((v) => v.metres < parent) &&
        lanes.keys.every((id) => run.laneMetres(id).every((m) => m < parent))) {
      return (run: run, error: 'Keng rulon metrajini eng uzun kadrga moslang.');
    }
    if (!limits.allows(width)) {
      return (
        run: run,
        error:
            'Bichim eni ${preparationCuttingNumber(limits.minimum)}–${preparationCuttingNumber(limits.maximum)} mm oralig‘ida bo‘lishi kerak.'
      );
    }
    final budget = preparationVariantLimit(_settings);
    if (run.variantMetres > budget + 1e-7) {
      return (
        run: run,
        error:
            'Variant metraji ${preparationCuttingNumber(budget)} m chegaradan oshdi.'
      );
    }
    for (final entry in _orders.entries) {
      final available = entry.value.availableMetres;
      if (available != null && run.output(entry.key) > available + 1e-7) {
        return (
          run: run,
          error: '${entry.value.label} uchun qolgan metrajdan oshib ketdi.'
        );
      }
    }
    if (_formula == null && _savedFormula == null) {
      return (run: run, error: 'Shnek formulasini tanlang.');
    }
    if (_warehouse == null && !widget.framesOnly) {
      return (run: run, error: 'Tayyor rulonlar omborini tanlang.');
    }
    return (run: run, error: null);
  }

  Future<void> _save(CuttingRun run) async {
    if (!_current || _saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final saved = await _api.preparationSaveCuttingEdit(
        widget.source,
        {
          ...preparationCuttingPlanPayload(
            materialId: _materialId,
            mixedMaterials: _mixedMaterials,
            micron: _micronValue!,
            run: run,
            widths: {
              for (final entry in _orders.entries) entry.key: entry.value.width
            },
            formulaId: _formula?.id,
          ),
          'warehouse': _warehouse,
        },
      );
      if (mounted && _current) Navigator.of(context).pop(saved);
    } catch (error) {
      if (!_current) return;
      setState(() => _saveError = cuttingWorkError(error));
    } finally {
      if (_current) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: AppShell(
          title: 'Rulon #${widget.source.id}',
          subtitle: widget.framesOnly
              ? 'Kadrlarni tahrirlash'
              : 'Bichimni tahrirlash',
          nativeTopBar: true,
          nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
          contentPadding: EdgeInsets.zero,
          child: ListenableBuilder(
            listenable: AppSession.instance.revision,
            builder: (context, _) {
              if (!_current) return const SizedBox.shrink();
              if (_loadError case final error?) {
                return Center(
                    child: TextButton(
                        onPressed: _load, child: Text('$error Qayta urinish')));
              }
              if (_materials == null) {
                return const Center(child: AppLoadingIndicator());
              }
              final (run: run, error: error) = _calculate();
              return ListView(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
                children: [
                  if (!widget.framesOnly)
                    _section('Rulon parametrlari', [
                      DropdownButtonFormField<String>(
                        initialValue: _warehouse,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Tayyor rulonlar ombori'),
                        items: [
                          for (final warehouse in _warehouses)
                            DropdownMenuItem(
                                value: warehouse, child: Text(warehouse)),
                        ],
                        onChanged: _saving
                            ? null
                            : (warehouse) =>
                                _change(() => _warehouse = warehouse),
                      ),
                      if (!_mixedMaterials)
                        DropdownButtonFormField<String>(
                          initialValue: _materials!
                                  .any((item) => item.materialId == _materialId)
                              ? _materialId
                              : null,
                          isExpanded: true,
                          decoration:
                              const InputDecoration(labelText: 'Xomashyo'),
                          items: [
                            for (final item in _materials!)
                              DropdownMenuItem(
                                  value: item.materialId,
                                  child: Text(item.materialName)),
                          ],
                          onChanged: _saving
                              ? null
                              : (material) {
                                  if (material == null ||
                                      material == _materialId) {
                                    return;
                                  }
                                  _change(() {
                                    _materialId = material;
                                    _formula = null;
                                  });
                                },
                        ),
                      _number('Mikron', _micron, (value) => _micron = value,
                          whole: true),
                      _number('Rulon metraji (m)', _parentMetres,
                          (value) => _parentMetres = value),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Shnek formulasi'),
                        subtitle: Text(_mixedMaterials && _formula != null
                            ? '${_formula!.name} · ${_formula!.materialName}'
                            : _formula?.name ?? _savedFormula?.name ?? 'Formulani tanlang'),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: _saving || _materialId.isEmpty
                            ? null
                            : _pickFormula,
                      ),
                    ]),
                  _section('Buyurtmalar', [
                    for (final entry in _orders.entries)
                      KeyedSubtree(
                        key: ValueKey(entry.key),
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  '${entry.value.label} · ${preparationCuttingNumber(entry.value.width)} mm')),
                          SizedBox(
                              width: 84,
                              child: _number('Kadr', entry.value.lanes,
                                  (value) => entry.value.lanes = value,
                                  whole: true)),
                          IconButton(
                            tooltip: 'Buyurtmani chiqarish',
                            onPressed: _saving
                                ? null
                                : () => _change(() {
                                      _orders.remove(entry.key);
                                      _variants.removeWhere((variant) =>
                                          variant.orderId == entry.key);
                                    }),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ]),
                      ),
                    TextButton.icon(
                      onPressed: _saving ||
                              _materialId.isEmpty ||
                              (_micronValue ?? 0) < 1
                          ? null
                          : _addOrder,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Buyurtma qo‘shish'),
                    ),
                  ]),
                  _section('Variantlar', [
                    for (final variant in _variants)
                      KeyedSubtree(
                          key: ObjectKey(variant),
                          child: variant.hadavoy
                              ? Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).hadavoySurface,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(children: [
                                    Expanded(child: _number('Hadavoy eni (mm)', variant.width,
                                        (value) => variant.width = value)),
                                    const SizedBox(width: 8),
                                    Expanded(child: _number('Metraji (m)', variant.metres,
                                        (value) => variant.metres = value)),
                                    IconButton(
                                      tooltip: 'Hadavoy kadrni o‘chirish',
                                      onPressed: _saving ? null : () => _change(() => _variants.remove(variant)),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ]),
                                )
                              : _variantFields(variant)),
                    TextButton.icon(
                      onPressed: _saving
                          ? null
                          : () => _change(() => _variants.add(_EditVariant())),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Variant qo‘shish'),
                    ),
                  ]),
                  _section('Bichim hisobi', [
                    if (run?.rolls case final rolls?)
                      Text(rolls.label(preparationCuttingNumber)),
                    if (run != null) ...[
                      Text(
                          'Jami en: ${preparationCuttingNumber(run.width)} mm'),
                      for (final entry in _orders.entries)
                        PreparationCuttingOrderSummary(
                          label: entry.value.label,
                          lanes: run.lanes[entry.key]!,
                          width: entry.value.width,
                          metres: run.output(entry.key),
                          lengths: run.variants.any((v) => v.orderId == entry.key && v.laneIndex != null)
                              ? run.laneMetres(entry.key) : null,
                        ),
                    ],
                    if ((_saveError ?? error) case final message?)
                      Text(message,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: run == null || error != null || _saving
                          ? null
                          : () => unawaited(_save(run)),
                      child: Text(_saving ? 'Saqlanmoqda…' : 'Saqlash'),
                    ),
                  ]),
                ],
              );
            },
          ),
        ),
      );

  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppSegmentSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      );

  Widget _variantFields(_EditVariant variant) => Column(
        children: [
          Row(children: [
            Expanded(
                child: DropdownButtonFormField<String>(
              initialValue: variant.orderId ?? '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Variant manbasi'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Bo‘sh endan')),
                for (final entry in _orders.entries)
                  DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value.label,
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => _change(
                      () {
                        variant.orderId = value == '' ? null : value;
                        variant.laneIndex = null;
                      }),
            )),
            IconButton(
              tooltip: 'Variantni olib tashlash',
              onPressed: _saving
                  ? null
                  : () => _change(() => _variants.remove(variant)),
              icon: const Icon(Icons.close_rounded),
            ),
          ]),
          if (variant.orderId == null)
            Row(children: [
              Expanded(
                  child: _number('Variant eni (mm)', variant.width,
                      (value) => variant.width = value)),
              const SizedBox(width: 8),
              Expanded(
                  child: _number(
                      'Kadr', variant.lanes, (value) => variant.lanes = value,
                      whole: true)),
            ])
          else
            _number(variant.laneIndex == null ? 'Bitta kadr metraji (m)' :
                '${variant.laneIndex! + 1}-kadr astatkasi (m)', variant.metres,
                (value) => variant.metres = value,
                key: variant.laneIndex == null ? const ValueKey('variant-metres') : ObjectKey(variant)),
        ],
      );

  Widget _number(String label, String value, ValueChanged<String> change,
          {bool whole = false, Key? key}) =>
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: TextFormField(
          key: key,
          enabled: !_saving,
          initialValue: value,
          keyboardType: TextInputType.numberWithOptions(decimal: !whole),
          decoration: InputDecoration(labelText: label),
          onChanged: (value) => _change(() => change(value.trim())),
        ),
      );
}

String _editNumber(double value) => value == value.truncateToDouble()
    ? value.toInt().toString()
    : value.toString();

double? _positiveNumber(String raw) {
  final value = double.tryParse(raw.trim().replaceAll(',', '.'));
  return value != null && value.isFinite && value > 0 ? value : null;
}

class _EditOrder {
  _EditOrder(this.label, this.width, this.lanes, {this.availableMetres});
  final String label;
  final double width;
  final double? availableMetres;
  String lanes;
}

class _EditVariant {
  _EditVariant(
      {this.hadavoy = false, this.orderId, this.laneIndex, this.width = '', this.lanes = '1', this.metres = ''});
  final bool hadavoy;
  String? orderId;
  int? laneIndex;
  String width, lanes, metres;
}
