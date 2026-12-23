import '../logic/preparation_cutting.dart';
import 'preparation_models.dart';

typedef PreparationWorkMap = ({
  List<PreparationCuttingJob> jobs,
  String version
});

PreparationCuttingJob? preparationCuttingQueueHead(
        List<PreparationCuttingJob> jobs) =>
    jobs.where((job) => job.occupiesMachine).firstOrNull ??
    jobs.where((job) => job.canReorder).firstOrNull;

bool preparationCanOpen(List<PreparationCuttingJob> jobs, int id) {
  final row = jobs.where((job) => job.id == id).firstOrNull;
  return row != null &&
      (row.wire['queue_allowed'] as bool? ??
          preparationCuttingQueueHead(jobs)?.id == id);
}

class PreparationCuttingWarehouse {
  const PreparationCuttingWarehouse({required this.id, required this.name});

  factory PreparationCuttingWarehouse.fromJson(Map<String, dynamic> json) =>
      PreparationCuttingWarehouse(
        id: json['id'] as String,
        name: json['name'] as String,
      );

  final String id, name;
}

class PreparationCuttingJob {
  final Map<String, dynamic> wire;
  PreparationCuttingJob.fromJson(Map<String, dynamic> json)
      : wire = json,
        id = json['id'] as int,
        revision = json['revision'] as int,
        status = json['status'] as String,
        controlState = json['control_state'] as String? ?? 'active',
        controlNote = json['control_note'] as String? ?? '',
        workerId = json['worker_id'] as String?,
        submittedAt = _readDate(json['submitted_at'])!,
        startedAt = _readDate(json['started_at']),
        completedAt = _readDate(json['completed_at']),
        reportedRemainder = (json['reported_remainder_m'] as num).toDouble(),
        rollDetached = json['roll_detached'] as bool?,
        detachedRolls = _readRolls(json['detached_rolls']),
        plan = PreparationCuttingPlan.fromJson(_object(json['plan'])),
        completion = json['completion'] == null
            ? null
            : PreparationCuttingCompletion.fromJson(
                _object(json['completion']));

  final int id, revision;
  final String status, controlState, controlNote;
  final String? workerId;
  final DateTime submittedAt;
  final DateTime? startedAt, completedAt;
  final double reportedRemainder;
  final bool? rollDetached;
  final List<PreparationCuttingRoll> detachedRolls;
  final PreparationCuttingPlan plan;
  final PreparationCuttingCompletion? completion;

  double get actualRemainder =>
      reportedRemainder + (completion?.remainder ?? 0) +
      (completion?.rolls ?? detachedRolls)
          .fold<double>(0, (sum, roll) => sum + roll.astatka);

  Map<String, double> get orderRemainders {
    final totals = <String, double>{
      for (final entry in (wire['order_remainders'] as Map? ?? const {}).entries)
        entry.key as String: (entry.value as num).toDouble(),
    };
    for (final roll in completion?.rolls ?? detachedRolls) {
      final id = roll.orderId;
      if (id != null && roll.astatka > 0) {
        totals[id] = (totals[id] ?? 0) + roll.astatka;
      }
    }
    return totals;
  }

  double? get remainingParentMetres {
    // Order-sized outputs may share the same web. Do not guess its consumption.
    if (detachedRolls.any((r) => r.orderId != null)) return null;
    return detachedRolls.fold<double>(plan.parentMetres, (m, r) => m - r.metres)
        .clamp(0.0, plan.parentMetres).toDouble();
  }

  double? get nextParentMetres {
    final rolls = plan.rolls;
    if (rolls == null) return plan.parentMetres;
    final remaining = remainingParentMetres;
    if (remaining == null || remaining <= 0) return null;
    return CuttingRollPlan(remaining, rolls.limit).next;
  }

  bool get canReorder =>
      controlState == 'active' &&
      (status == 'pending' || status == 'paused') &&
      plan.formula != null;
  bool get canEdit => status == 'pending' && controlState == 'active';
  bool get releaseRequested =>
      controlState == 'freeze_requested' ||
      controlState == 'early_close_requested';
  bool get blocksSequence => status == 'in_progress' || releaseRequested;
  bool get occupiesMachine =>
      status == 'in_progress' || (status == 'paused' && rollDetached != true);
}

class PreparationCuttingPlan {
  PreparationCuttingPlan.fromJson(Map<String, dynamic> json)
      : manualCut = json['manual_cut'] == true,
        laneOrder = (json['lane_order'] as List? ?? const []).cast<String>(),
        materialId = json['material_id'] as String? ?? '',
        material = json['material_name'] as String,
        mixedMaterials = json['mixed_materials'] == true,
        micron = json['micron'] as int,
        width = (json['width_mm'] as num).toDouble(),
        rollLimit = (json['roll_limit_m'] as num?)?.toDouble(),
        parentMetres = (json['parent_metres'] as num).toDouble(),
        warehouse = json['warehouse'] as String?,
        extraWidth = (json['extra_width_mm'] as num).toDouble(),
        formula = json['preparation_formula'] == null
            ? null
            : PreparationCuttingFormula.fromJson(
                _object(json['preparation_formula'])),
        orders = _objects(json['orders'])
            .map(PreparationCuttingOrder.fromJson)
            .toList(growable: false),
        variants = _objects(json['variants'])
            .map(PreparationCuttingVariant.fromJson)
            .toList(growable: false);

  final String materialId, material;
  final bool manualCut;
  final List<String> laneOrder;
  final bool mixedMaterials;
  final int micron;
  final String? warehouse;
  final double width, parentMetres, extraWidth;
  final double? rollLimit;
  CuttingRollPlan? get rolls => (rollLimit ?? 0) > 0
      ? CuttingRollPlan(parentMetres, rollLimit!) : null;
  final PreparationCuttingFormula? formula;
  final List<PreparationCuttingOrder> orders;
  final List<PreparationCuttingVariant> variants;

  String? laneDetails(PreparationCuttingVariant variant,
      String Function(double) number) {
    final split = rolls;
    if (!manualCut || variant.orderId == null || split == null || split.count <= 1) {
      return null;
    }
    final lane = variant.lanes == 1
        ? '${(variant.laneIndex ?? 0) + 1}-kadr'
        : '${variant.lanes} ta kadrning har birida';
    return '$lane\n${split.laneDetails(parentMetres - variant.metresPerLane, number)}';
  }

  double get rollWidth => width - extraWidth;

  double get plannedOverrunMetres => variants
      .where((v) => v.orderId != null || v.hadavoy)
      .fold(0.0, (sum, v) => sum + (v.hadavoy
          ? parentMetres - v.metresPerLane : v.lanes * v.metresPerLane));

  Map<String, List<double>> get individualLengths {
    final result = <String, List<double>>{};
    for (final variant in variants) {
      final index = variant.laneIndex;
      if (index == null) continue;
      final order = orders.firstWhere((o) => o.id == variant.orderId);
      final lengths = result.putIfAbsent(order.id,
          () => List.filled(order.lanes, parentMetres));
      lengths[index] = parentMetres - variant.metresPerLane;
    }
    return result;
  }

  Iterable<PreparationCuttingOrder> get fullLengthOrders =>
      orders.where((order) => variants.where((v) => v.orderId == order.id)
          .fold<int>(0, (sum, v) => sum + v.lanes) < order.lanes);
}

class PreparationCuttingFormula {
  PreparationCuttingFormula.fromJson(Map<String, dynamic> json)
      : name = json['variant_name'] as String,
        code = json['variant_code'] as String? ?? '',
        screws = PreparationFormula.listFromJson(json),
        additives = PreparationFormulaLine.listFromJson(json['additives']);

  final String name, code;
  final List<PreparationFormula> screws;
  final List<PreparationFormulaLine> additives;
}

class PreparationCuttingOrder {
  PreparationCuttingOrder.fromJson(Map<String, dynamic> json)
      : id = json['order_id'] as String,
        code = json['code'] as String,
        title = json['title'] as String,
        lanes = json['lanes'] as int,
        width = (json['width_mm'] as num).toDouble(),
        metres = (json['metres'] as num).toDouble();

  final String id, code, title;
  final int lanes;
  final double width, metres;

  String get label =>
      [code, title].where((text) => text.isNotEmpty).join(' · ');
}

class PreparationCuttingVariant {
  PreparationCuttingVariant.fromJson(Map<String, dynamic> json)
      : orderId = json['order_id'] as String?,
        hadavoy = json['hadavoy'] == true,
        laneIndex = json['lane_index'] as int?,
        lanes = json['lanes'] as int,
        width = (json['width_mm'] as num).toDouble(),
        metresPerLane = (json['metres_per_lane'] as num).toDouble();

  final String? orderId;
  final int lanes;
  final double width, metresPerLane;
  final int? laneIndex;
  final bool hadavoy;
  String get lanePrefix => laneIndex == null ? '' : '${laneIndex! + 1}-kadr · ';
}

class PreparationCuttingCompletion {
  PreparationCuttingCompletion.fromJson(Map<String, dynamic> json)
      : remainder = (json['remainder_m'] as num).toDouble(),
        note = json['note'] as String,
        rolls = _readRolls(json['rolls']);

  final double remainder;
  final String note;
  final List<PreparationCuttingRoll> rolls;

  double get totalMetres => rolls.fold(0.0, (sum, roll) => sum + roll.metres);
}

typedef PreparationCuttingRoll = ({
  String? orderId,
  int? variantIndex,
  double astatka,
  List<({String orderId, String code, int? index, int count, double metres})>? laneTails,
  double metres,
  double? width,
  double? kg,
  String? barcode,
});

List<PreparationCuttingRoll> _readRolls(Object? value) {
  if (value == null) return const [];
  return _objects(value)
      .map((roll) => (
            orderId: roll['order_id'] as String?,
            variantIndex: roll['variant_index'] as int?,
            astatka: double.tryParse(roll['astatka']?['metres'] as String? ?? '') ?? 0,
            laneTails: roll['lane_astatka'] == null ? null : [
              for (final tail in _objects(roll['lane_astatka']))
                (
                  orderId: tail['order_id'] as String,
                  code: tail['code'] as String,
                  index: tail['lane_index'] as int?,
                  count: tail['lanes'] as int,
                  metres: double.parse(tail['metres'] as String),
                ),
            ],
            metres: (roll['metres'] as num).toDouble(),
            width: (roll['width_mm'] as num?)?.toDouble(),
            kg: (roll['kg'] as num?)?.toDouble(),
            barcode: roll['barcode'] as String?,
          ))
      .toList(growable: false);
}

Map<String, dynamic> _object(Object? value) =>
    Map<String, dynamic>.from(value as Map);

Iterable<Map<String, dynamic>> _objects(Object? value) =>
    (value as List).map(_object);

DateTime? _readDate(Object? value) => value == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch((value as int) * 1000, isUtc: true);
