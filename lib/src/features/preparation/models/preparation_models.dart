import 'dart:math';

enum PreparationWorkerApparatus {
  preparation('Asosiy tayyorlov apparati'),
  large('Katta Rezka'),
  small('Kichik Rezka'),
  metalayzer('Metalayzer');

  const PreparationWorkerApparatus(this.label);

  final String label;

  static PreparationWorkerApparatus? fromJson(Object? value) =>
      value == null ? null : values.byName(value as String);
}

typedef PreparationMachineChoice = ({
  PreparationWorkerApparatus stage,
  String? id,
  String label,
});

class PreparationRezkaMachine {
  const PreparationRezkaMachine({
    required this.id,
    required this.name,
    required this.stage,
    required this.width,
    required this.diameter,
    required this.active,
  });

  final String id, name;
  final PreparationWorkerApparatus stage;
  final int width;
  final bool diameter, active;

  static List<PreparationRezkaMachine> parse(Object? rows) => [
        for (final row in (rows as List? ?? const []).cast<Map>())
          PreparationRezkaMachine(
            id: row['apparatus_id'] as String,
            name: row['name'] as String,
            stage: PreparationWorkerApparatus.fromJson(row['stage'])!,
            width: row['stage'] == 'metalayzer' ? 0 : row['max_width_mm'] as int,
            diameter: row['diameter_enabled'] == true,
            active: row['active'] == true,
          ),
      ];

  PreparationMachineChoice get choice =>
      (stage: stage, id: id, label: active ? name : '$name · Nofaol');
}

BigInt preparationDecimal(String raw, {bool allowZero = false}) {
  final text = raw.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(text)) {
    throw const FormatException(
        'Musbat son kiriting (ko‘pi bilan 6 kasr xona)');
  }
  final parts = text.split('.');
  final value = BigInt.parse(parts[0]) * BigInt.from(1000000) +
      BigInt.parse((parts.length == 1 ? '' : parts[1]).padRight(6, '0'));
  if ((!allowZero && value == BigInt.zero) ||
      value > BigInt.parse('999999999999999999')) {
    throw const FormatException('Miqdor ruxsat etilgan chegaradan tashqarida');
  }
  return value;
}

String preparationDecimalText(BigInt value) {
  final scale = BigInt.from(1000000);
  return '${value ~/ scale}.${(value % scale).toString().padLeft(6, '0')}';
}

String preparationRequiredKg(String orderKg, String percent) {
  final kg = preparationDecimal(orderKg);
  final pct = preparationDecimal(percent);
  if (pct > BigInt.from(100000000)) {
    throw const FormatException('Foiz 100 dan oshmasligi kerak');
  }
  final result = (kg * pct + BigInt.from(50000000)) ~/ BigInt.from(100000000);
  if (result == BigInt.zero) {
    throw const FormatException('Hisoblangan sarf 0.000001 kg dan kichik');
  }
  return preparationDecimalText(result);
}

/// Round once after applying both mass shares, retaining micro-kg precision.
String preparationScrewLineKg(String materialKg, String screwPercent, String seriesPercent) {
  final mass = preparationDecimal(materialKg);
  final screw = preparationDecimal(screwPercent);
  final series = preparationDecimal(seriesPercent);
  final hundred = BigInt.from(100000000);
  if (screw > hundred || series > hundred) {
    throw const FormatException('Foiz 100 dan oshmasligi kerak');
  }
  final divisor = hundred * hundred;
  final result = (mass * screw * series + divisor ~/ BigInt.two) ~/ divisor;
  if (result == BigInt.zero) {
    throw const FormatException('Hisoblangan sarf 0.000001 kg dan kichik');
  }
  return preparationDecimalText(result);
}

/// Allocate the complete screw mixture at micro-kg precision.
List<String> preparationFormulaLineMasses(
  String mixtureKg,
  List<PreparationFormulaLine> lines,
) {
  final mass = preparationDecimal(mixtureKg);
  final hundred = BigInt.from(100000000);
  final percents = lines.map((line) => preparationDecimal(line.percent)).toList();
  var basePercent = BigInt.zero;
  var additivePercent = BigInt.zero;
  for (final (index, line) in lines.indexed) {
    if (line.additive) {
      additivePercent += percents[index];
    } else {
      basePercent += percents[index];
    }
  }
  if (basePercent != hundred || additivePercent >= hundred) {
    throw const FormatException('Aralashma foizlari noto‘g‘ri');
  }

  final divisor = hundred * hundred;
  final numerators = [
    for (final (index, line) in lines.indexed)
      mass * percents[index] * (line.additive ? hundred : hundred - additivePercent),
  ];
  return _allocatePreparationMass(mass, numerators, divisor)
      .map(preparationDecimalText)
      .toList(growable: false);
}

/// Additives use the finished mass. Screw shares use the mass left over.
({String baseKg, List<String> additiveKg, Map<String, String> screwKg})
    preparationRecipeMasses(
  String mixtureKg,
  List<PreparationFormulaLine> additives,
  List<PreparationFormula> screws,
) {
  final mass = preparationDecimal(mixtureKg);
  final hundred = BigInt.from(100000000);
  final percents = additives.map((line) => preparationDecimal(line.percent)).toList();
  final total = percents.fold(BigInt.zero, (sum, percent) => sum + percent);
  if (total >= hundred) {
    throw const FormatException('Qo‘shimchalar jami 100% dan kichik bo‘lishi kerak');
  }
  final masses = _allocatePreparationMass(
    mass,
    [mass * (hundred - total), for (final percent in percents) mass * percent],
    hundred,
  );
  final base = masses.first;
  final screwMasses = preparationFormulaSharesComplete(screws)
      ? _allocatePreparationMass(
          base,
          [for (final screw in screws) base * preparationDecimal(screw.sharePercent!)],
          hundred,
        )
      : const <BigInt>[];
  return (
    baseKg: preparationDecimalText(base),
    additiveKg: masses.skip(1).map(preparationDecimalText).toList(growable: false),
    screwKg: {
      for (final (index, kg) in screwMasses.indexed)
        screws[index].name: preparationDecimalText(kg),
    },
  );
}

List<BigInt> _allocatePreparationMass(
  BigInt mass,
  List<BigInt> numerators,
  BigInt divisor,
) {
  final quantities = [for (final numerator in numerators) numerator ~/ divisor];
  final unallocated = mass - quantities.fold(BigInt.zero, (sum, kg) => sum + kg);
  // Assign leftover micro-kg to the largest fractional remainders.
  final order = List<int>.generate(numerators.length, (index) => index)
    ..sort((a, b) {
      final remainder = (numerators[b] % divisor).compareTo(numerators[a] % divisor);
      return remainder != 0 ? remainder : a.compareTo(b);
    });
  for (final index in order.take(unallocated.toInt())) {
    quantities[index] += BigInt.one;
  }
  return quantities;
}

BigInt? preparationFormulaShareTotal(List<PreparationFormula> formulas) {
  if (formulas.isEmpty) return null;
  var total = BigInt.zero;
  for (final formula in formulas) {
    final share = formula.sharePercent;
    if (share == null) return null;
    try {
      final percent = preparationDecimal(share);
      if (percent > BigInt.from(100000000)) return null;
      total += percent;
    } on FormatException {
      return null;
    }
  }
  return total;
}

bool preparationFormulaSharesComplete(List<PreparationFormula> formulas) =>
    preparationFormulaShareTotal(formulas) == BigInt.from(100000000);

String preparationDisplay(String value) => value.contains('.')
    ? value.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
    : value;

/// Display an estimate to hundredths without rounding small positive amounts to zero.
String preparationEstimatedKgDisplay(String value) {
  final units = preparationDecimal(value);
  final hundredths = (units + BigInt.from(5000)) ~/ BigInt.from(10000);
  if (hundredths == BigInt.zero) return '< 0.01';
  return '${hundredths ~/ BigInt.from(100)}.'
      '${(hundredths % BigInt.from(100)).toString().padLeft(2, '0')}';
}

String newPreparationRequestId() {
  final random = Random.secure();
  return 'prep-${DateTime.now().microsecondsSinceEpoch}-'
      '${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

class PreparationSectionCoverage {
  PreparationSectionCoverage.fromJson(Map<String, dynamic> json)
      : kg = (json['kg'] as num).toDouble(),
        used30 = (json['used_30'] as num?)?.toDouble(),
        shared = json['shared'] == true,
        usageUnassigned = json['usage_unassigned'] == true;

  final double kg;
  final double? used30;
  final bool shared, usageUnassigned;
}

class PreparationMaterial {
  PreparationMaterial.fromJson(Map<String, dynamic> json)
      : code = json['item_code'] as String,
        name = json['name'] as String,
        canReceive = json['can_receive'] != false,
        isSeriyo = json['is_seriyo'] as bool?,
        receiptWarehouses = json.containsKey('receipt_warehouses')
            ? _preparationWarehouseKeys(json['receipt_warehouses'])
            : null,
        visibleWarehouses = json.containsKey('visible_warehouses')
            ? _preparationWarehouseKeys(json['visible_warehouses'])
            : null,
        sectionCoverage = {
          if (json['section_coverage'] case final List rows)
            for (final row in rows.whereType<Map<String, dynamic>>())
              row['warehouse'] as String: PreparationSectionCoverage.fromJson(row),
        },
        balances = _preparationBalances(json['balances']),
        consumableBalances = json.containsKey('consumable_balances')
            ? _preparationBalances(json['consumable_balances'])
            : null;
  final String code, name;
  final bool canReceive;
  final bool? isSeriyo;
  final Set<String>? receiptWarehouses;
  final Set<String>? visibleWarehouses;
  final Map<String, PreparationSectionCoverage> sectionCoverage;
  final Map<String, String> balances;
  final Map<String, String>? consumableBalances;
  String available(String? warehouse) => balances[warehouse] ?? '0';
  String consumable(String? warehouse) =>
      (consumableBalances ?? balances)[warehouse] ?? '0';

  bool canReceiveIn(String? warehouse, List<String> legacyMaterialWarehouses) =>
      receiptWarehouses?.contains(warehouse?.trim().toLowerCase()) ??
      (canReceive &&
          legacyMaterialWarehouses.contains(warehouse) &&
          visibleIn(warehouse));

  bool visibleIn(String? warehouse) {
    final key = warehouse?.trim().toLowerCase();
    if (key == null || key.isEmpty) return false;
    final scope = visibleWarehouses;
    return scope == null || scope.contains(key);
  }
}

class PreparationOwnedMaterial {
  const PreparationOwnedMaterial({
    required this.code,
    required this.name,
    required this.warehouses,
  });
  factory PreparationOwnedMaterial.fromJson(Map<String, dynamic> json) =>
      PreparationOwnedMaterial(
        code: json['item_code'] as String,
        name: json['name'] as String,
        warehouses: _preparationWarehouseList(json['warehouses']),
      );
  final String code, name;
  final List<String> warehouses;
}

class PreparationOrder {
  PreparationOrder.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        code = json['code'] as String? ?? '',
        title = json['title'] as String? ?? '',
        kg = json['order_kg'] as String,
        widthMm = double.tryParse(json['width_mm']?.toString() ?? ''),
        saved = json['saved'] == true;
  final String id, code, title, kg;
  final double? widthMm;
  final bool saved;
  String get label => '${code.isEmpty ? id : code} — $title';
}

List<String> _preparationWarehouseList(dynamic raw) => raw is List
    ? raw.whereType<String>().toList(growable: false)
    : const [];

Set<String> _preparationWarehouseKeys(Object? raw) => _preparationWarehouseList(raw)
    .map((warehouse) => warehouse.trim().toLowerCase())
    .where((warehouse) => warehouse.isNotEmpty)
    .toSet();

Map<String, String> _preparationBalances(Object? raw) => {
      if (raw is List)
        for (final balance in raw)
          balance['warehouse'] as String: balance['kg'] as String,
    };

class PreparationSnapshot {
  PreparationSnapshot.fromJson(Map<String, dynamic> json)
      : warehouses = _preparationWarehouseList(json['warehouses']),
        assignedWarehouses =
            _preparationWarehouseList(json['assigned_warehouses']),
        assignedWarehouseIds = {
          if (json['assigned_warehouse_ids'] case final Map warehouseIds)
            for (final entry in warehouseIds.entries)
              entry.key as String: entry.value as String,
        },
        materialWarehouses =
            _preparationWarehouseList(json['material_warehouses']),
        managedWarehouses =
            _preparationWarehouseList(json['managed_warehouses']),
        materials = (json['materials'] as List)
            .map((m) => PreparationMaterial.fromJson(
                Map<String, dynamic>.from(m as Map)))
            .toList(),
        orders = (json['orders'] as List)
            .map((m) =>
                PreparationOrder.fromJson(Map<String, dynamic>.from(m as Map)))
            .toList(),
        history = (json['history'] as List)
            .map((m) => Map<String, dynamic>.from(m as Map))
            .toList(),
        responsibilities = (json['responsibilities'] as List? ?? const [])
            .map((m) => PreparationResponsibility.fromJson(
                Map<String, dynamic>.from(m as Map)))
            .toList();
  final List<String> warehouses;
  final List<String> assignedWarehouses;
  final Map<String, String> assignedWarehouseIds;
  final List<String> materialWarehouses;
  final List<String> managedWarehouses;
  final List<PreparationMaterial> materials;
  final List<PreparationOrder> orders;
  final List<Map<String, dynamic>> history;
  final List<PreparationResponsibility> responsibilities;
}

class PreparationResponsibility {
  const PreparationResponsibility({
    required this.materialId,
    required this.materialName,
    this.estimatedKg,
  });
  factory PreparationResponsibility.fromJson(Map<String, dynamic> json) =>
      PreparationResponsibility(
        materialId: (json['material_id'] as String? ?? '').trim(),
        materialName: (json['material_name'] as String? ?? '').trim(),
        estimatedKg: json['estimated_kg'] as String?,
      );
  Map<String, String> toJson() =>
      {'material_id': materialId, 'material_name': materialName};
  final String materialId;
  final String materialName;
  final String? estimatedKg;
}

class PreparationPendingCommand {
  const PreparationPendingCommand(
      {required this.kind, required this.payload, required this.requestId});
  final String kind, requestId;
  final Map<String, dynamic> payload;
  Map<String, dynamic> toJson() =>
      {'kind': kind, 'payload': payload, 'request_id': requestId};
  factory PreparationPendingCommand.fromJson(Map<String, dynamic> json) =>
      PreparationPendingCommand(
          kind: json['kind'] as String,
          requestId: json['request_id'] as String,
          payload: Map<String, dynamic>.from(json['payload'] as Map));
}

class PreparationFormulaSet {
  const PreparationFormulaSet({
    required this.id,
    required this.name,
    required this.productCode,
    required this.productTitle,
    required this.orderCodes,
    required this.formulas,
    this.sortAt = 0,
  });
  factory PreparationFormulaSet.fromJson(Map<String, dynamic> json) =>
      PreparationFormulaSet(
        id: json['set_id'] as String,
        name: json['name'] as String,
        productCode: json['product_code'] as String,
        productTitle: json['product_title'] as String,
        orderCodes: List<String>.from(json['order_codes'] as List),
        sortAt: (json['sort_at'] as int?) ?? 0,
        formulas: (json['formulas'] as List)
            .map((entry) => PreparationScopedFormula.fromJson({
                  'product_code': json['product_code'],
                  ...Map<String, dynamic>.from(entry as Map),
                }))
            .toList(),
      );
  final String id, name, productCode, productTitle;
  final int sortAt;
  final List<String> orderCodes;
  final List<PreparationScopedFormula> formulas;

  PreparationFormulaSet copyWith({
    String? name,
    List<PreparationScopedFormula>? formulas,
  }) => PreparationFormulaSet(
        id: id,
        name: name ?? this.name,
        productCode: productCode,
        productTitle: productTitle,
        orderCodes: orderCodes,
        formulas: formulas ?? this.formulas,
        sortAt: sortAt,
      );
}

class PreparationScopedFormula {
  PreparationScopedFormula.fromJson(Map<String, dynamic> json)
      : materialId = json['material_id'] as String,
        materialName = json['material_name'] as String,
        variantId = json['variant_id'] as String? ?? '',
        variantName = json['variant_name'] as String? ?? '',
        formula = PreparationFormula.fromJson(json);
  final String materialId, materialName;
  final String variantId, variantName;
  final PreparationFormula formula;
}

class PreparationFormulaVariant {
  const PreparationFormulaVariant({required this.id, required this.name,
    this.code = '', this.formulaCount = 0, this.sharesComplete = false});
  factory PreparationFormulaVariant.fromJson(Map<String, dynamic> json) =>
      PreparationFormulaVariant(id: json['id'] as String, name: json['name'] as String,
        code: (json['formula_code'] as String? ?? '').trim(),
        formulaCount: (json['formula_count'] as num?)?.toInt() ?? 0,
        sharesComplete: json['shares_complete'] == true);
  final String id, name, code;
  final int formulaCount;
  final bool sharesComplete;
}

// The ERP catalog uses a nonempty scope key for both products and materials.
const preparationMaterialRecipeScopePrefix = '@preparation/material/';

String preparationMaterialRecipeScope(String materialId) =>
    '$preparationMaterialRecipeScopePrefix${materialId.trim().toLowerCase()}';

class PreparationFormulaCatalogEntry {
  PreparationFormulaCatalogEntry.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        code = (json['formula_code'] as String? ?? '').trim(),
        name = json['name'] as String,
        productCode = json['product_code'] as String,
        productTitle = json['product_title'] as String,
        setName = json['set_name'] as String? ?? '',
        materialId = json['material_id'] as String,
        materialName = json['material_name'] as String,
        additionalMaterials = [
          for (final raw in json['additional_materials'] as List? ?? const [])
            PreparationResponsibility.fromJson(Map<String, dynamic>.from(raw as Map)),
        ],
        orderCodes = List<String>.from(json['order_codes'] as List),
        sortAt = (json['sort_at'] as int?) ?? 0,
        sharesComplete = json['shares_complete'] == true,
        canCreate = json['can_create'] == true;

  final String id, code, name, productCode, productTitle, setName;
  final String materialId, materialName;
  final int sortAt;
  final List<String> orderCodes;
  final bool canCreate, sharesComplete;
  final List<PreparationResponsibility> additionalMaterials;

  Iterable<PreparationResponsibility> get compatibleMaterials sync* {
    yield PreparationResponsibility(materialId: materialId, materialName: materialName);
    yield* additionalMaterials;
  }

  String get materialNames => compatibleMaterials
      .map((item) => item.materialName)
      .where((name) => name.isNotEmpty)
      .join(', ');

  bool matchesMaterial(String? selected) => selected == null ||
      compatibleMaterials.any((item) =>
          item.materialId.trim().toLowerCase() == selected.trim().toLowerCase());

  bool get materialOnly =>
      productCode == preparationMaterialRecipeScope(materialId);
}

class PreparationFormulaLine {
  const PreparationFormulaLine({
    required this.itemCode,
    required this.name,
    required this.percent,
    this.additive = false,
  });
  factory PreparationFormulaLine.fromJson(Map<String, dynamic> json) =>
      PreparationFormulaLine(
        itemCode: (json['item_code'] as String? ?? '').trim(),
        name: (json['name'] as String? ?? '').trim(),
        percent: (json['percent'] as String? ?? '').trim(),
        additive: json['additive'] == true,
      );
  static List<PreparationFormulaLine> listFromJson(Object? raw) => [
        if (raw is List)
          for (final entry in raw)
            if (entry is Map)
              PreparationFormulaLine.fromJson(Map<String, dynamic>.from(entry)),
      ];

  Map<String, Object> toJson() => {
        'item_code': itemCode,
        'percent': percent,
        if (additive) 'additive': true,
      };
  final String itemCode;
  final String name;
  final String percent;
  final bool additive;
}

class PreparationFormula {
  const PreparationFormula({
    required this.productCode,
    required this.name,
    required this.lines,
    this.code = '',
    this.sharePercent,
  });
  factory PreparationFormula.fromJson(Map<String, dynamic> json) {
    final sorted = PreparationFormulaLine.listFromJson(json['lines'])
      ..sort((a, b) {
        if (a.additive != b.additive) return a.additive ? 1 : -1;
        final byName =
            a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0
            ? byName
            : a.itemCode.compareTo(b.itemCode);
      });
    final rawName = json['name'] as String?;
    return PreparationFormula(
      code: (json['formula_code'] as String? ?? '').trim(),
      productCode: (json['product_code'] as String? ?? '').trim(),
      name: (rawName == null || rawName.trim().isEmpty)
          ? 'Asosiy'
          : rawName.trim(),
      lines: List<PreparationFormulaLine>.unmodifiable(sorted),
      sharePercent: json['share_percent'] as String?,
    );
  }

  /// GET /formulas javobi: {"product_code":..., "formulas":[...]}.
  /// Nom bo'yicha alifbo tartibida saralanadi.
  static List<PreparationFormula> listFromJson(Map<String, dynamic> json) {
    final productCode = (json['product_code'] as String? ?? '').trim();
    final raw = json['formulas'];
    if (raw is! List) return const [];
    final formulas = [
      for (final e in raw)
        if (e is Map)
          PreparationFormula.fromJson({
            'product_code': productCode,
            ...Map<String, dynamic>.from(e),
          }),
    ]..sort((a, b) {
        final byName =
            a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : a.name.compareTo(b.name);
      });
    return List<PreparationFormula>.unmodifiable(formulas);
  }

  final String productCode;
  final String code;
  final String name;
  final List<PreparationFormulaLine> lines;
  final String? sharePercent;
}
