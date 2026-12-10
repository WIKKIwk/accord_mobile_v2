import '../../../core/models/preparation_output_note.dart';
import 'preparation_cutting_work.dart';

export '../../../core/models/preparation_output_note.dart';

String _text(Map<String, dynamic> json, String key) =>
    json[key]?.toString() ?? '';

String _identity(Map<String, dynamic> json, String key) {
  final value = _text(json, key).trim();
  if (value.isEmpty) {
    throw const FormatException('Ishlab chiqarish ma’lumoti noto‘g‘ri');
  }
  return value;
}

int _count(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) {
    throw const FormatException('Ishlab chiqarish miqdori noto‘g‘ri');
  }
  return value;
}

String _amount(Map<String, dynamic> json, String key) {
  final value = _text(json, key);
  if (!RegExp(r'^\d+(\.\d{1,6})?$').hasMatch(value)) {
    throw const FormatException('Ishlab chiqarish miqdori noto‘g‘ri');
  }
  return value;
}

Map<String, dynamic>? _recipe(Map<String, dynamic> json) {
  final value = json['preparation_formula'];
  if (value == null) return null;
  if (value is! Map) throw const FormatException('Formula ma’lumoti noto‘g‘ri');
  return Map<String, dynamic>.unmodifiable(value.cast<String, dynamic>());
}

List<T> _items<T>(Map<String, dynamic> json, String key,
    T Function(Map<String, dynamic>) decode) {
  final value = json[key];
  if (value is! List) {
    throw const FormatException('Ishlab chiqarish ro‘yxati noto‘g‘ri');
  }
  return List<T>.unmodifiable(value.map((entry) {
    if (entry is! Map) {
      throw const FormatException('Ishlab chiqarish yozuvi noto‘g‘ri');
    }
    return decode(entry.cast<String, dynamic>());
  }));
}

Map<String, dynamic> _object(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! Map) {
    throw const FormatException('Ishlab chiqarish yozuvi topilmadi');
  }
  return value.cast<String, dynamic>();
}

sealed class PreparationProductionRow {
  const PreparationProductionRow();
  String get journalKey;
}

class PreparationProductionOrder extends PreparationProductionRow {
  PreparationProductionOrder.fromJson(Map<String, dynamic> json)
      : id = _identity(json, 'order_id'),
        code = _text(json, 'order_code'),
        title = _text(json, 'order_title'),
        customerName = _text(json, 'customer_name'),
        activeBatchCount = _count(json, 'active_batch_count'),
        batchCount = _count(json, 'batch_count'),
        rollCount = _count(json, 'roll_count'),
        netKg = _amount(json, 'total_net_kg'),
        lengthM = _amount(json, 'total_length_m'),
        lastActivityAt = _text(json, 'last_activity_at'),
        legacyNote = PreparationOutputNote.fromJson(json['preparation_note']);
  final String id, code, title, customerName, netKg, lengthM, lastActivityAt;
  final int activeBatchCount, batchCount, rollCount;
  final PreparationOutputNote? legacyNote;
  String get displayCode => code.isEmpty ? id : code;
  @override
  String get journalKey => id;
}

class PreparationJournalCut {
  PreparationJournalCut.fromJson(Map<String, dynamic> json)
      : jobId = _count(json, 'job_id'),
        order = PreparationCuttingOrder.fromJson(_object(json, 'allocation')),
        parents = _items(json, 'parents', PreparationJournalCutRoll.fromJson),
        outputs = _items(json, 'outputs', PreparationJournalCutRoll.fromJson);

  final int jobId;
  final PreparationCuttingOrder order;
  final List<PreparationJournalCutRoll> parents, outputs;
}

class PreparationJournalCutRoll {
  PreparationJournalCutRoll.fromJson(Map<String, dynamic> json)
      : barcode = _identity(json, 'barcode'),
        width = _amount(json, 'width_mm'),
        metres = _amount(json, 'metres'),
        kg = json['kg'] == null ? null : _amount(json, 'kg'),
        parentBarcode = json['parent_barcode'] as String?;

  final String barcode, width, metres;
  final String? kg, parentBarcode;
}

class PreparationProductionBatch extends PreparationProductionRow {
  PreparationProductionBatch.fromJson(Map<String, dynamic> json)
      : cutting = json['cutting'] == null ? null : PreparationJournalCut.fromJson(_object(json, 'cutting')),
        id = _identity(json, 'batch_id'),
        batchCode = _text(json, 'batch_code'),
        orderId = _text(json, 'order_id'),
        orderCode = _text(json, 'order_code'),
        orderTitle = _text(json, 'order_title'),
        itemCode = _text(json, 'item_code'),
        itemName = _text(json, 'item_name'),
        warehouse = _text(json, 'warehouse'),
        active = json['active'] == true,
        startedAt = _text(json, 'started_at'),
        endedAt = _text(json, 'ended_at'),
        lastActivityAt = _text(json, 'last_activity_at'),
        rollCount = _count(json, 'roll_count'),
        netKg = _amount(json, 'total_net_kg'),
        lengthM = _amount(json, 'total_length_m'),
        formula = _recipe(json),
        note = PreparationOutputNote.fromJson(json['batch_note']);
  final PreparationJournalCut? cutting;
  final String id,
      batchCode,
      orderId,
      orderCode,
      orderTitle,
      itemCode,
      itemName,
      warehouse,
      startedAt,
      endedAt,
      lastActivityAt,
      netKg,
      lengthM;
  final bool active;
  final int rollCount;
  final Map<String, dynamic>? formula;
  final PreparationOutputNote? note;
  bool get canAttachNote => id.startsWith('batch:') && id.length > 6;
  @override
  String get journalKey => id;
  String get displayItem => itemName.isEmpty ? itemCode : itemName;
  String get formulaName =>
      formula?['variant_name']?.toString() ?? 'Formula qayd etilmagan';
}

class PreparationProductionRoll extends PreparationProductionRow {
  PreparationProductionRoll.fromJson(Map<String, dynamic> json)
      : epc = _identity(json, 'epc'),
        receiptName = _text(json, 'receipt_name'),
        batchId = _text(json, 'batch_id'),
        orderId = _text(json, 'order_id'),
        orderCode = _text(json, 'order_code'),
        orderTitle = _text(json, 'order_title'),
        itemCode = _text(json, 'item_code'),
        itemName = _text(json, 'item_name'),
        warehouse = _text(json, 'warehouse'),
        netKg = _amount(json, 'net_kg'),
        grossKg = json['gross_kg'] == null ? null : _amount(json, 'gross_kg'),
        lengthM = json['length_m'] == null ? null : _amount(json, 'length_m'),
        widthMm = json['width_mm'] == null ? null : _amount(json, 'width_mm'),
        micron = json['micron'] == null ? null : _amount(json, 'micron'),
        printedAt = _text(json, 'printed_at'),
        onPaddon = json['on_paddon'] == true,
        formula = _recipe(json),
        batchNote = PreparationOutputNote.fromJson(json['batch_note']),
        rollNote = PreparationOutputNote.fromJson(json['roll_note']);
  final String epc,
      receiptName,
      batchId,
      orderId,
      orderCode,
      orderTitle,
      itemCode,
      itemName,
      warehouse,
      netKg,
      printedAt;
  final String? grossKg, lengthM, widthMm, micron;
  final bool onPaddon;
  final Map<String, dynamic>? formula;
  final PreparationOutputNote? batchNote, rollNote;
  @override
  String get journalKey => receiptName.isEmpty ? epc : receiptName;
}

class PreparationMaterialPaddon extends PreparationProductionRow {
  PreparationMaterialPaddon.fromJson(Map<String, dynamic> json)
    : id = _identity(json, 'paddon_id'),
      code = _identity(json, 'paddon_code'),
      name = _text(json, 'name').trim(),
      warehouse = _identity(json, 'warehouse'),
      remainingKg = _amount(json, 'remaining_kg'),
      unweighedCount = json['unweighed_count'] == null
          ? 0
          : _count(json, 'unweighed_count'),
      contents = _items(json, 'contents', PreparationPaddonContent.fromJson);

  final String id, code, name, warehouse, remainingKg;
  final int unweighedCount;
  final List<PreparationPaddonContent> contents;

  int get remainingCount =>
      contents.fold(0, (total, item) => total + (item.remainingCount ?? 0));
  String get title => name.isEmpty ? 'Paddon $code' : name;
  String get qrPayload => 'raw-material-paddon:$code';

  @override
  String get journalKey => id;
}

class PreparationPaddonSelection {
  PreparationPaddonSelection.fromJson(Map<String, dynamic> json)
      : batchIds = List<String>.unmodifiable(
          json['batch_ids'] as List? ??
              [if (json['batch_id'] != null) _identity(json, 'batch_id')],
        ),
        totalRolls = _count(json, 'total_rolls'),
        receiptNamesByWarehouse = _warehouseReceipts(
          _object(json, 'receipt_names_by_warehouse'),
        ),
        skipped = Map<String, int>.unmodifiable(_object(json, 'skipped')),
        transferWarehouses = Set<String>.unmodifiable(
          (json['transfer_warehouses'] as List? ?? const []).cast<String>(),
        ),
        transferReceiptNamesByWarehouse = _warehouseReceipts(
          json['transfer_receipt_names_by_warehouse'] == null
              ? const {}
              : _object(json, 'transfer_receipt_names_by_warehouse'),
        ),
        packedRolls = json['packed_rolls'] == null
            ? const []
            : _items(json, 'packed_rolls', PreparationPackedRoll.fromJson) {
    final sources = {
      for (final entry in receiptNamesByWarehouse.entries)
        for (final name in entry.value) name: entry.key,
    };
    final skippedCount = skipped.values.fold(0, (sum, count) => sum + count);
    if (sources.length != eligibleCount ||
        sources.keys.any((name) => name.trim().isEmpty) ||
        transferReceiptNamesByWarehouse.entries.any((entry) =>
            entry.key.trim().isEmpty ||
            entry.value.isEmpty ||
            entry.value.toSet().length != entry.value.length ||
            entry.value.any((name) =>
                !sources.containsKey(name) || sources[name] == entry.key)) ||
        skipped.values.any((count) => count <= 0) ||
        totalRolls != eligibleCount + skippedCount ||
        (json['packed_rolls'] != null &&
            packedRolls.length != (skipped['packed'] ?? 0))) {
      throw const FormatException('Rulonlar tanlovi noto‘g‘ri');
    }
  }

  final List<String> batchIds;
  final int totalRolls;
  final Map<String, List<String>> receiptNamesByWarehouse;
  final Map<String, int> skipped;
  final Set<String> transferWarehouses;
  final Map<String, List<String>> transferReceiptNamesByWarehouse;
  final List<PreparationPackedRoll> packedRolls;

  static Map<String, List<String>> _warehouseReceipts(
    Map<String, dynamic> data,
  ) =>
      Map.unmodifiable(data.map((warehouse, names) =>
          MapEntry(warehouse, List<String>.unmodifiable(names as List))));

  int get eligibleCount =>
      receiptNamesByWarehouse.values.fold(0, (sum, names) => sum + names.length);

  List<String> receiptsFor(String? warehouse) {
    final local = receiptNamesByWarehouse[warehouse] ?? const <String>[];
    if (transferReceiptNamesByWarehouse[warehouse] case final transfers?) {
      return [...local, ...transfers];
    }
    return transferWarehouses.contains(warehouse)
        ? receiptNamesByWarehouse.values.expand((names) => names).toList()
        : local;
  }
}

class PreparationPackedRoll {
  const PreparationPackedRoll({
    required this.barcode,
    required this.paddonCode,
    this.paddonName = '',
  });

  PreparationPackedRoll.fromJson(Map<String, dynamic> json)
      : barcode = _identity(json, 'barcode'),
        paddonName = _text(json, 'paddon_name'),
        paddonCode = _text(json, 'paddon_code');

  final String barcode, paddonName, paddonCode;
}

class PreparationPaddonContent {
  PreparationPaddonContent.fromJson(Map<String, dynamic> json)
      : itemName = _identity(json, 'item_name'),
        lotNumber = _text(json, 'lot_number'),
        lineNo = json['line_no'] == null ? null : _count(json, 'line_no'),
        openUnitNo =
            json['open_unit_no'] == null ? null : _count(json, 'open_unit_no'),
        preparedBarcode = json['prepared_barcode'] as String?,
        issuableCount = json['issuable_count'] == null
            ? null
            : _count(json, 'issuable_count'),
        widthMm = json['width_mm'] == null ? null : _amount(json, 'width_mm'),
        micron = json['micron'] == null ? null : _amount(json, 'micron'),
        remainingKg = _amount(json, 'remaining_kg'),
        unitKg = json['unit_kg'] == null ? null : _amount(json, 'unit_kg'),
        remainingCount = json['remaining_count'] == null
            ? null
            : _count(json, 'remaining_count'),
        unweighedCount = json['unweighed_count'] == null
            ? 0
            : _count(json, 'unweighed_count'),
        kind = _text(json, 'kind');

  final String itemName, lotNumber, remainingKg, kind;
  final String? unitKg, widthMm, micron, preparedBarcode;
  final int? lineNo, remainingCount, openUnitNo, issuableCount;
  int get availableCount => issuableCount ?? remainingCount ?? 0;
  final int unweighedCount;
  String get unit => switch (kind) {
        'bag' => 'qop',
        'roll' => 'rulon',
        _ => 'birlik',
      };
}

class PreparationPaddonIssue {
  PreparationPaddonIssue.fromJson(Map<String, dynamic> json)
      : id = _identity(json, 'issue_id'),
        paddonCode = _identity(json, 'paddon_code'),
        destination = _identity(json, 'destination'),
        destinationKind = _text(json, 'destination_kind'),
        labelWarehouse = _identity(json, 'label_warehouse'),
        awaitsTransfer = json['transfer_status'] == 'requested',
        fromSplit = _text(json, 'raw_material_split_id').isNotEmpty,
        existingQr = json['existing_qr'] == true,
        tracksPrint = json['print_tracking'] == true,
        legacyPrint = json['legacy_print'] == true,
        printStates = {
          for (final entry
              in (json['print_states'] as Map? ?? const {}).entries)
            entry.key as String: PreparationPaddonPrintState.fromJson(
                Map<String, dynamic>.from(entry.value as Map)),
        },
        remainderKg =
            json['remainder_kg'] == null ? null : _amount(json, 'remainder_kg'),
        labels = _items(json, 'labels', PreparationPaddonLabel.fromJson) {
    if (labels.isEmpty ||
        labels.map((label) => label.barcode).toSet().length != labels.length) {
      throw const FormatException('Xomashyo yorliqlari noto‘g‘ri');
    }
  }

  final String id, paddonCode, destination, destinationKind, labelWarehouse;
  String get destinationTitle => fromSplit
      ? 'Rezka • $destination'
      : switch (destinationKind) {
          'warehouse' => '$destination • Ombor',
          'state' => '$destination • State',
          _ => destination,
        };
  final bool awaitsTransfer, fromSplit, tracksPrint, legacyPrint, existingQr;
  final String? remainderKg;
  final Map<String, PreparationPaddonPrintState> printStates;
  final List<PreparationPaddonLabel> labels;
}

class PreparationPaddonPrintState {
  PreparationPaddonPrintState.fromJson(Map<String, dynamic> json)
      : attempt = _identity(json, 'attempt'),
        printed = json['printed'] as bool;
  final String attempt;
  final bool printed;
}

class PreparationPaddonLabel {
  PreparationPaddonLabel.fromJson(Map<String, dynamic> json)
      : barcode = _identity(json, 'barcode'),
        itemCode = _identity(json, 'item_code'),
        unitNo = json['unit_no'] == null ? null : _count(json, 'unit_no'),
        itemName = _identity(json, 'item_name'),
        lotNumber = _text(json, 'lot_number'),
        widthMm = json['width_mm'] == null ? null : _amount(json, 'width_mm'),
        micron = json['micron'] == null ? null : _amount(json, 'micron'),
        kg = _amount(json, 'kg');

  final String barcode, itemCode, itemName, lotNumber, kg;
  final String? widthMm, micron;
  final int? unitNo;
}

class PreparationJournalCheckpoint {
  const PreparationJournalCheckpoint(this.version, this.hashes);

  final String version;
  final List<String> hashes;

  static PreparationJournalCheckpoint? decode(Object? value) {
    if (value is! Map ||
        value['version'] is! String ||
        value['hashes'] is! List) {
      return null;
    }
    final version = value['version'] as String;
    final hashes = value['hashes'] as List;
    if (version.isEmpty ||
        hashes.any((hash) => hash is! String || hash.isEmpty)) {
      return null;
    }
    final ordered = List<String>.unmodifiable(hashes.cast<String>());
    if (ordered.toSet().length != ordered.length) return null;
    return PreparationJournalCheckpoint(version, ordered);
  }

  Map<String, dynamic> toJson() => {'version': version, 'hashes': hashes};
}

abstract class PreparationProductionPage {
  PreparationProductionPage(Map<String, dynamic> json)
      : hasMore = json['has_more'] == true,
        nextOffset =
            json['next_offset'] is int ? json['next_offset'] as int : null,
        journalCheckpoint =
            PreparationJournalCheckpoint.decode(json['journal_sync']) {
    if (json['has_more'] is! bool ||
        (hasMore && (nextOffset == null || nextOffset! <= 0))) {
      throw const FormatException('Ishlab chiqarish sahifasi noto‘g‘ri');
    }
  }
  final bool hasMore;
  final int? nextOffset;
  final PreparationJournalCheckpoint? journalCheckpoint;
}

class PreparationProductionOrdersPage extends PreparationProductionPage {
  PreparationProductionOrdersPage.fromJson(super.json)
      : orders = _items(json, 'orders', PreparationProductionOrder.fromJson);
  final List<PreparationProductionOrder> orders;
}

class PreparationProductionBatchesPage extends PreparationProductionPage {
  PreparationProductionBatchesPage.fromJson(super.json)
      : batches = _items(json, 'batches', PreparationProductionBatch.fromJson);
  final List<PreparationProductionBatch> batches;
}

class PreparationProductionRollsPage extends PreparationProductionPage {
  PreparationProductionRollsPage.fromJson(super.json)
      : rolls = _items(json, 'rolls', PreparationProductionRoll.fromJson);
  final List<PreparationProductionRoll> rolls;
}

class PreparationMaterialPaddonsPage extends PreparationProductionPage {
  PreparationMaterialPaddonsPage.fromJson(super.json)
      : paddons = _items(json, 'paddons', PreparationMaterialPaddon.fromJson);

  final List<PreparationMaterialPaddon> paddons;
}

class PreparationProductionOrderPage extends PreparationProductionPage {
  PreparationProductionOrderPage.fromJson(super.json)
      : order = PreparationProductionOrder.fromJson(_object(json, 'order')),
        batches = _items(json, 'batches', PreparationProductionBatch.fromJson);
  final PreparationProductionOrder order;
  final List<PreparationProductionBatch> batches;
}

class PreparationProductionBatchPage extends PreparationProductionPage {
  PreparationProductionBatchPage.fromJson(super.json)
      : batch = PreparationProductionBatch.fromJson(_object(json, 'batch')),
        rolls = _items(json, 'rolls', PreparationProductionRoll.fromJson);
  final PreparationProductionBatch batch;
  final List<PreparationProductionRoll> rolls;
}
