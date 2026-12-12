import '../../../core/api/mobile_api.dart';
import '../../shared/models/app_models.dart';
import '../models/production_map_models.dart';
import 'production_map_chain.dart';

class OpeningWipBatchEntry {
  const OpeningWipBatchEntry({required this.record, required this.batch});
  final AdminOpeningWipRecord record;
  final AdminOpeningWipBatch batch;
}

List<String> openingWipApparatusOptions(
  Iterable<AdminOpeningWipRecord> records,
) {
  final values = <String>{};
  for (final record in activeOpeningWipRecords(records)) {
    final apparatus = openingWipSourceApparatus(record);
    if (apparatus.isNotEmpty) values.add(apparatus);
  }
  final sorted = values.toList(growable: false);
  sorted
      .sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  return sorted;
}

String openingWipSourceApparatus(AdminOpeningWipRecord record) {
  final candidates = [
    record.intake.sourceApparatus.trim(),
    record.intake.entryApparatus.trim(),
  ];
  for (final candidate in candidates) {
    if (candidate.isNotEmpty && canonicalApparatusIdIsValid(candidate)) {
      return candidate;
    }
  }
  return '';
}

List<OpeningWipBatchEntry> openingWipBatchEntries(
  Iterable<AdminOpeningWipRecord> records,
  String selectedApparatus,
) {
  final selected = selectedApparatus.trim();
  final entries = <OpeningWipBatchEntry>[];
  for (final record in records) {
    if (record.intake.status.trim().toLowerCase() == 'cancelled') continue;
    final sourceApparatus = openingWipSourceApparatus(record);
    if (selected.isNotEmpty && sourceApparatus != selected) continue;
    for (final batch in record.batches) {
      if (batch.wipStatus.trim().toLowerCase() == 'void') continue;
      entries.add(OpeningWipBatchEntry(record: record, batch: batch));
    }
  }
  return entries;
}

List<AdminOpeningWipRecord> activeOpeningWipRecords(
  Iterable<AdminOpeningWipRecord> records,
) {
  return [
    for (final record in records)
      if (record.intake.status.trim().toLowerCase() != 'cancelled' &&
          record.batches.any(
            (batch) => batch.wipStatus.trim().toLowerCase() != 'void',
          ))
        record,
  ];
}

bool openingWipBatchCanDelete(AdminOpeningWipBatch batch) {
  return batch.wipStatus.trim().toLowerCase() == 'waiting' &&
      batch.usedBySessionId.trim().isEmpty &&
      batch.usedByApparatus.trim().isEmpty &&
      batch.processedBySessionId.trim().isEmpty &&
      batch.processedByApparatus.trim().isEmpty;
}

ProductionMapSaved? openingWipOrderForId(
  List<ProductionMapSaved> orders,
  String orderId,
) {
  final normalized = orderId.trim();
  for (final order in orders) {
    if (order.map.id.trim() == normalized) return order;
  }
  return null;
}

List<ProductionMapChainStage> openingWipSourceStages(
  ProductionMapSaved? order,
  Map<String, Map<String, String>> stageStatesByOrderId,
) {
  if (order == null) return const [];
  return productionMapOpeningWipSourceStages(
    map: order.map,
    stageStates: stageStatesByOrderId[order.map.id.trim()] ?? const {},
  ).where((stage) {
    final apparatusId = stage.apparatusId?.trim() ?? '';
    return apparatusId.isNotEmpty && canonicalApparatusIdIsValid(apparatusId);
  }).toList(growable: false);
}

List<ProductionMapSaved> openingWipEligibleOrders({
  required List<ProductionMapSaved> orders,
  required Map<String, Map<String, String>> stageStatesByOrderId,
}) {
  return [
    for (final order in orders)
      if (openingWipSourceStages(order, stageStatesByOrderId).isNotEmpty) order,
  ];
}
