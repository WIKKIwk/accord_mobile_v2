import 'dart:math';

import '../../metalayzer/models/metalayzer_material.dart';

import '../../preparation/models/preparation_cutting_work.dart';

final _scale = BigInt.from(1000000);
final _maximum = BigInt.parse('999999999999999999');

BigInt rawSplitQuantity(String raw, {bool allowZero = false}) {
  final value = raw.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(value)) {
    throw const FormatException('Son kiriting (ko‘pi bilan 6 kasr xona)');
  }
  final parts = value.split('.');
  final units = BigInt.parse(parts[0]) * _scale +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(6, '0'));
  if (units > _maximum ||
      units < BigInt.zero ||
      (!allowZero && units == BigInt.zero)) {
    throw const FormatException('Miqdor ruxsat etilgan chegaradan tashqarida');
  }
  return units;
}

String rawSplitDecimal(BigInt units) =>
    '${units.isNegative ? '-' : ''}${units.abs() ~/ _scale}.${(units.abs() % _scale).toString().padLeft(6, '0')}';

BigInt rawSplitDifference(String raw) {
  if (!RegExp(r'^-?\d+(\.\d{1,6})?$').hasMatch(raw)) {
    throw const FormatException('Farq miqdori noto‘g‘ri');
  }
  final parts = raw.replaceFirst('-', '').split('.');
  final absolute = BigInt.parse(parts[0]) * _scale +
      BigInt.parse(parts.length == 1 ? '0' : parts[1].padRight(6, '0'));
  if (absolute > _maximum * BigInt.two) {
    throw const FormatException('Farq chegaradan tashqarida');
  }
  return raw.startsWith('-') ? -absolute : absolute;
}

String rawSplitDisplay(String value) =>
    rawSplitDisplayUnits(rawSplitQuantity(value, allowZero: true));

String rawSplitDisplayUnits(BigInt units) =>
    rawSplitDecimal(units).replaceFirst(RegExp(r'\.?0+$'), '');

String newRawSplitRequestId() {
  final random = Random.secure();
  return 'split-${DateTime.now().microsecondsSinceEpoch}-${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}

String _required(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Noto‘g‘ri javob: $key');
  }
  return value;
}

typedef RawSplitLane = ({String code, String width, bool hadavoy});

RawSplitLane _readLane(Map lane) => (
      code: lane['code'] as String,
      width: lane['width_mm'] as String,
      hadavoy: lane['code'] == 'Hadavoy' &&
          (lane['order_id'] as String? ?? '').isEmpty,
    );

class RawSplitRoll {
  final Map<String, dynamic> wire;
  final MetalayzerMaterial? material;
  bool get queueBlocked => wire['queue_blocked'] == true;

  RawSplitRoll.metalayzer(MetalayzerMaterial value, {bool blocked = false, Map<String,dynamic>? row})
      : material = value,
        wire = {
          'stock_id': value.stockId, 'id': value.stockId, 'barcode': value.barcode,
          'item_code': value.itemCode, 'item_name': value.itemName,
          'warehouse': value.warehouse, 'qty': value.qty, 'uom': value.uom,
          'is_metalayzer': value.isMetalayzer,
          ...?row, ...value.work,
          if (blocked) 'queue_blocked': true,
        },
        stockId = value.stockId ?? '',
        barcode = value.barcode,
        warehouse = value.warehouse,
        itemCode = value.itemCode,
        itemName = value.itemName.isEmpty ? value.itemCode : value.itemName,
        kg = '', widthMm = '', micron = '',
        lanes = const [], cuttingOrders = const [], guide = null,
        paused = (row ?? value.work)['paused'] == true, diameterEnabled = false, diameterMm = null,
        startedAt = DateTime.tryParse((row ?? value.work)['started_at'] as String? ?? ''),
        revision = (row ?? value.work)['revision'] as String?, grossKg = null, bobinaKg = null, lengthM = null {
    if (stockId.isEmpty || warehouse.isEmpty) {
      throw const FormatException('Xomashyo ma’lumotlari olinmadi');
    }
  }

  static RawSplitRoll metalayzerRow(Map<String, dynamic> json, {bool marked = false}) {
    final value = MetalayzerMaterial.fromJson(json, allowZero: marked);
    if (value.isMetalayzer != marked || (marked && json['id'] != value.stockId)) {
      throw const FormatException('Metalayzer holati noto‘g‘ri');
    }
    return RawSplitRoll.metalayzer(value, row:json, blocked: json['queue_blocked'] == true);
  }

  RawSplitRoll.fromJson(Map<String, dynamic> json)
      : material = null,
        wire = json,
        stockId = _required(json, 'stock_id'),
        lanes = [
          for (final lane in json['lanes'] as List? ?? const [])
            _readLane(lane),
        ],
        guide = switch (json['guidance']) {
          final Map<String, dynamic> value => RawSplitGuide.fromJson(value),
          _ => null,
        },
        cuttingOrders = [
          for (final order in json['cutting_orders'] as List? ?? const [])
            PreparationCuttingOrder.fromJson(order as Map<String, dynamic>),
        ],
        paused = json['paused'] == true,
        diameterEnabled = json['diameter_enabled'] == true,
        diameterMm = json['diameter_mm'] as String?,
        startedAt = DateTime.tryParse(json['started_at'] as String? ?? ''),
        revision = json['revision'] as String?,
        barcode = _required(json, 'barcode'),
        warehouse = _required(json, 'warehouse'),
        itemCode = _required(json, 'item_code'),
        itemName = _required(json, 'item_name'),
        kg = _required(json, 'kg'),
        grossKg = json['gross_kg'] as String?,
        bobinaKg = json['bobina_kg'] as String?,
        lengthM = json['length_m'] as String?,
        widthMm = _required(json, 'width_mm'),
        micron = _required(json, 'micron') {
    rawSplitQuantity(kg);
    if (diameterMm != null) rawSplitQuantity(diameterMm!);
    rawSplitQuantity(widthMm);
    rawSplitQuantity(micron);
    if (lengthM != null && lengthM!.trim().isNotEmpty) {
      rawSplitQuantity(lengthM!);
    }
    if ((grossKg == null) != (bobinaKg == null) ||
        (grossKg != null &&
            rawSplitQuantity(grossKg!) -
                    rawSplitQuantity(bobinaKg!, allowZero: true) !=
                rawSplitQuantity(kg))) {
      throw const FormatException('Brutto, babina va netto hisobi noto‘g‘ri');
    }
  }
  ({String code, String metres})? get astatka {
    if (wire['astatka'] case final Map actual) {
      return (code: actual['code'] as String, metres: actual['metres'] as String);
    }
    return null;
  }

  late final overruns = _laneOverruns(wire['lanes'] as List? ?? const []);
  final List<PreparationCuttingOrder> cuttingOrders;
  final List<RawSplitLane> lanes;
  final RawSplitGuide? guide;
  final DateTime? startedAt;
  final String? revision, diameterMm;
  final bool paused, diameterEnabled;
  final String? grossKg, bobinaKg, lengthM;
  bool get isHadavoy => lanes.isNotEmpty && lanes.every((lane) => lane.hadavoy);

  String get labelName {
    if (material != null) return itemName;
    final base = itemName.trim().replaceFirst(
        RegExp(r'\s*\d+(?:[.,]\d+)?\s*/\s*\d+(?:[.,]\d+)?\s*$'), '');
    final prefix = isHadavoy && !base.startsWith('Hadavoy · ') ? 'Hadavoy · ' : '';
    return '$prefix${base.trim()} ${rawSplitDisplay(widthMm)}/${rawSplitDisplay(micron)}'
        .trim();
  }

  final String stockId,
      barcode,
      warehouse,
      itemCode,
      itemName,
      kg,
      widthMm,
      micron;
}

class RawSplitGuide {
  RawSplitGuide.fromJson(Map<String, dynamic> json)
      : status = _required(json, 'status'),
        apparatusName = json['apparatus_name'] as String?,
        message = json['message'] as String?,
        masterPlanned = json['master_planned'] == true,
        alternative = switch (json['alternative_cut']) {
          final Map<String, dynamic> value => RawSplitGuidedCut.fromJson(value),
          _ => null,
        },
        cut = switch (json['cut']) {
          final Map<String, dynamic> value => RawSplitGuidedCut.fromJson(value),
          _ => null,
        };

  final String status;
  final String? apparatusName, message;
  final bool masterPlanned;
  final RawSplitGuidedCut? cut, alternative;
  bool get ready => status == 'ready' && cut != null;
}

typedef RawSplitOverrun = ({
  String? orderId,
  String code,
  String after,
  String metres,
});

Map<RawSplitOverrun, int> _laneOverruns(Iterable<dynamic> lanes) {
  final counts = <RawSplitOverrun, int>{};
  for (final lane in lanes) {
    if (lane['astatka'] case final Map tail) {
      final overrun = (
        orderId: lane['order_id'] as String?,
        code: lane['code'] as String,
        after: rawSplitDisplay(tail['after_m'] as String),
        metres: rawSplitDisplay(tail['metres'] as String),
      );
      counts[overrun] = (counts[overrun] ?? 0) + 1;
    }
  }
  return counts;
}

class RawSplitGuidedCut {
  RawSplitGuidedCut.fromJson(Map<String, dynamic> json)
      : mode = json['mode'] as String?,
        apparatusId = _required(json, 'apparatus_id'),
        stage = _required(json, 'stage'),
        trim = _required(json, 'trim_mm'),
        cutPositions = (json['cut_positions_mm'] as List).cast<String>(),
        overruns = _laneOverruns((json['outputs'] as List)
            .expand((output) => output['lanes'] as List)),
        outputs = [
          for (final output in json['outputs'] as List)
            (
              width: output['width_mm'] as String,
              orderId: output['order_id'] as String?,
              lanes: [
                for (final lane in output['lanes'] as List)
                  _readLane(lane),
              ],
            ),
        ];

  final Map<RawSplitOverrun, int> overruns;
  final String? mode;
  final String apparatusId, stage, trim;
  final List<String> cutPositions;
  final List<({String width, String? orderId, List<RawSplitLane> lanes})> outputs;
  bool get allowsZeroWaste => rawSplitQuantity(trim, allowZero: true) == BigInt.zero;
}

// Parallel frames use the same strip of the source roll.
BigInt rawSplitFeed(Iterable<String> lengths) =>
    lengths.map(rawSplitQuantity).reduce((a, b) => a > b ? a : b);

class RawSplitResult {
  final Map<String, dynamic> wire;
  RawSplitResult.fromJson(Map<String, dynamic> json)
      : wire = json,
        id = _required(json, 'id'),
        source = RawSplitRoll.fromJson(
            Map<String, dynamic>.from(json['source'] as Map)),
        cutMode = json['cut_mode'] as String?,
        cutPositions = (json['cut_positions_mm'] as List? ?? const []).cast<String>(),
        remainingKg = json['remaining_kg'] as String?,
        remainingLength = json['remaining_length_m'] as String?,
        sourceKg = _required(json, 'source_kg'),
        outputKg = _required(json, 'output_kg'),
        wasteKg = _required(json, 'waste_kg'),
        issueId = json['issue_id'] as String?,
        issueNote = json['issue_note'] as String?,
        differenceKg = json['difference_kg'] as String? ?? '0.000000',
        apparatus = json['apparatus'] as String?,
        durationSeconds = json['duration_seconds'] as int?,
        createdAt = json['created_at'] as String?,
        outputs = (json['outputs'] as List)
            .map((e) =>
                RawSplitRoll.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(growable: false) {
    final sum = outputs.fold(BigInt.zero, (a, b) => a + rawSplitQuantity(b.kg));
    if (outputs.isEmpty ||
        outputs.length > 100 ||
        outputs.map((o) => o.barcode).toSet().length != outputs.length ||
        outputs.map((o) => o.stockId).toSet().length != outputs.length ||
        partial != (remainingLength != null) ||
        rawSplitQuantity(source.kg) != rawSplitQuantity(sourceKg) +
            (partial ? rawSplitQuantity(remainingKg!) : BigInt.zero) ||
        (partial &&
            (rawSplitQuantity(wasteKg, allowZero: true) != BigInt.zero ||
             rawSplitQuantity(source.lengthM ?? '') != rawSplitQuantity(remainingLength!) +
                 rawSplitFeed(outputs.map((o) => o.lengthM ?? '')))) ||
        sum != rawSplitQuantity(outputKg) ||
        sum +
                rawSplitQuantity(wasteKg, allowZero: true) +
                rawSplitDifference(differenceKg) !=
            rawSplitQuantity(sourceKg) ||
        (issueId == null && rawSplitDifference(differenceKg) != BigInt.zero) ||
        (issueId != null &&
            (issueId!.isEmpty ||
                issueNote == null ||
                issueNote!.trim().isEmpty)) ||
        outputs.any((o) =>
            o.stockId == source.stockId ||
            o.barcode == source.barcode ||
            o.itemCode != source.itemCode ||
            o.warehouse != source.warehouse ||
            rawSplitQuantity(o.widthMm) > rawSplitQuantity(source.widthMm) ||
            rawSplitQuantity(o.micron) != rawSplitQuantity(source.micron))) {
      throw const FormatException('Bo‘lish natijasining hisobi noto‘g‘ri');
    }
  }
  final String? cutMode;
  final List<String> cutPositions;
  final String? remainingKg, remainingLength;
  bool get partial => remainingKg != null;
  final String id, sourceKg, outputKg, wasteKg, differenceKg;
  final String? issueId, issueNote;
  String get differenceLabel {
    final difference = rawSplitDifference(differenceKg);
    final kg =
        rawSplitDecimal(difference.abs()).replaceFirst(RegExp(r'\.?0+$'), '');
    return difference == BigInt.zero
        ? 'Muammo izoh bilan qayd etilgan'
        : '${difference.isNegative ? 'Izohli ortiqcha' : 'Izohli kamomad'}: $kg kg';
  }

  final int? durationSeconds;
  final String? apparatus, createdAt;
  final RawSplitRoll source;
  final List<RawSplitRoll> outputs;
}

class RawSplitSnapshot {
  RawSplitSnapshot.updated(RawSplitSnapshot previous,
      {required this.queue, required this.history, required this.revision,
      this.metalayzerHistory = const []})
      : epoch = previous.epoch,
        scope = previous.scope,
        apparatusName = previous.apparatusName,
        apparatus = previous.apparatus,
        warehouses = previous.warehouses,
        issues = previous.issues;

  RawSplitSnapshot.fromJson(Map<String, dynamic> json)
      : epoch = json['epoch'] as String? ?? '',
        scope = json['scope'] as String? ?? '',
        revision = json['rev'] as int? ?? -1,
        apparatusName = json['apparatus_name'] as String?,
        apparatus = json['apparatus'] as String?,
        warehouses = (json['warehouses'] as List).cast<String>(),
        queue = (json['queue'] as List?)
            ?.map((row) => json['apparatus'] == 'metalayzer'
                ? RawSplitRoll.metalayzerRow(row as Map<String, dynamic>)
                : RawSplitRoll.fromJson(row as Map<String, dynamic>))
            .toList(growable: false),
        metalayzerHistory = json['apparatus'] == 'metalayzer'
            ? [for (final row in json['history'] as List)
                RawSplitRoll.metalayzerRow(row as Map<String, dynamic>, marked: true)]
            : const [],
        history = json['apparatus'] == 'metalayzer' ? const [] : (json['history'] as List)
            .map((e) =>
                RawSplitResult.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(growable: false),
        issues = ((json['issues'] as List?) ?? const [])
            .map((e) =>
                RawSplitIssue.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(growable: false);
  final String epoch, scope;
  final int revision;
  final String? apparatus, apparatusName;
  bool get supportsDelta => queue != null && epoch.isNotEmpty &&
      scope.isNotEmpty && revision >= 0;
  final List<RawSplitRoll>? queue;
  final List<String> warehouses;
  bool get isMetalayzer => apparatus == 'metalayzer';
  final List<RawSplitRoll> metalayzerHistory;
  final List<RawSplitResult> history;
  final List<RawSplitIssue> issues;
}

/// Waste is measured, never inferred or silently replaced by the difference.
class RawSplitWasteCheck {
  RawSplitWasteCheck(this.source, this.output, String enteredWaste,
      {this.allowZeroWaste = false}) {
    try {
      waste = rawSplitQuantity(enteredWaste, allowZero: true);
    } on FormatException {
      waste = null;
    }
  }

  final BigInt source, output;
  final bool allowZeroWaste;
  late final BigInt? waste;
  BigInt? get difference => waste == null ? null : source - output - waste!;
  String? get kind => waste == null
      ? 'invalid_waste'
      : waste == BigInt.zero && !allowZeroWaste
          ? 'zero_waste'
          : difference! > BigInt.zero
              ? 'missing_weight'
              : difference! < BigInt.zero
                  ? 'excess_weight'
                  : null;

  String get message {
    if (waste == null) {
      return allowZeroWaste
          ? 'Atxot kg ni kiriting (atxot bo‘lmasa 0).'
          : 'Atxot kg ni kiriting (0 dan katta, ko‘pi bilan 6 kasr xona).';
    }
    final lines = <String>[];
    if (waste == BigInt.zero && !allowZeroWaste) {
      lines.add('Atxot 0 dan katta bo‘lishi kerak.');
    }
    final delta = difference!;
    final amount =
        rawSplitDecimal(delta.abs()).replaceFirst(RegExp(r'\.?0+$'), '');
    if (delta > BigInt.zero) {
      lines.add('$amount kg hisobga olinmagan — yetishmayapti.');
    }
    if (delta < BigInt.zero) lines.add('Asl vazndan $amount kg oshib ketdi.');
    return lines.join('\n');
  }
}

class RawSplitIssue {
  RawSplitIssue.fromJson(Map<String, dynamic> json)
      : id = _required(json, 'id'),
        requestId = _required(json, 'request_id'),
        source = RawSplitRoll.fromJson(
            Map<String, dynamic>.from(json['source'] as Map)),
        note = _required(json, 'note'),
        actorRef = _required(json, 'actor_ref'),
        actorName = _required(json, 'actor_name'),
        createdAt = DateTime.parse(_required(json, 'created_at')),
        enteredWaste = json['entered_waste_kg'] as String,
        outputs = (json['outputs'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(growable: false) {
    var sum = BigInt.zero;
    for (final output in outputs) {
      final net = rawSplitQuantity(_required(output, 'kg'));
      if (rawSplitQuantity(_required(output, 'gross_kg')) -
              rawSplitQuantity(_required(output, 'bobina_kg'),
                  allowZero: true) !=
          net) {
        throw const FormatException('Muammodagi netto hisobi noto‘g‘ri');
      }
      rawSplitQuantity(_required(output, 'width_mm'));
      sum += net;
    }
    check = RawSplitWasteCheck(rawSplitQuantity(source.kg), sum, enteredWaste);
    final delta = check.difference;
    final expectedDelta = delta == null
        ? null
        : '${delta.isNegative ? '-' : ''}${rawSplitDecimal(delta.abs())}';
    if (outputs.isEmpty ||
        outputs.length > 100 ||
        check.kind == null ||
        json['kind'] != check.kind ||
        rawSplitQuantity(_required(json, 'source_kg')) != check.source ||
        json['output_kg'] != rawSplitDecimal(sum) ||
        json['difference_kg'] != expectedDelta ||
        json['waste_kg'] !=
            (check.waste == null ? null : rawSplitDecimal(check.waste!))) {
      throw const FormatException('Muammo hisobining javobi noto‘g‘ri');
    }
  }

  final String id, requestId, note, actorRef, actorName, enteredWaste;
  final DateTime createdAt;
  final RawSplitRoll source;
  final List<Map<String, dynamic>> outputs;
  late final RawSplitWasteCheck check;
}
