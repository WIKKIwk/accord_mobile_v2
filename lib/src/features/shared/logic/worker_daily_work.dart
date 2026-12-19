import '../../../core/api/mobile_api.dart' show AdminProgressBatch;
import '../../../core/production/production_day.dart';
import '../../preparation/models/preparation_cutting_work.dart';
import '../../raw_material_split/models/raw_material_split_models.dart';

List<AdminProgressBatch> dailyWorkBatches(
  Iterable<AdminProgressBatch> batches,
  DateTime date,
) {
  final range = productionDayRange(date);
  final result = batches
      .where((batch) => productionDayIncludes(
          range, batch.startedAtUnix, batch.completedAtUnix))
      .toList();
  result.sort(
    (left, right) => _dailyWorkActivityUnix(right).compareTo(
      _dailyWorkActivityUnix(left),
    ),
  );
  return result;
}

int dailyWorkOrderCount(Iterable<AdminProgressBatch> batches) {
  return {
    for (final batch in batches)
      if (batch.orderId.trim().isNotEmpty) batch.orderId.trim(),
  }.length;
}

String _cleanDailyWorkOrderTitle(String raw) {
  var title = raw.trim();
  if (title.isEmpty) return '';
  final apparatIdx = title.toLowerCase().indexOf(', apparat:');
  if (apparatIdx > 0) {
    title = title.substring(0, apparatIdx).trim();
  } else {
    final bareIdx = title.toLowerCase().indexOf('apparat:');
    if (bareIdx > 0 && title.substring(0, bareIdx).trim().isNotEmpty) {
      title = title.substring(0, bareIdx).trim();
    }
  }
  title = title
      .replaceAll(
        RegExp(r'\s*yarim\s+tayyor\s+mahsulot\s*$', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'\s*tayyor\s+mahsulot\s*$', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'\s*полуфабрикат\s*$', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'\s*готовая\s+продукция\s*$', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'[,;:-]\s*$'),
        '',
      )
      .trim();
  if (title.toLowerCase() == 'wip' ||
      RegExp(r'^wip\s*\d*$', caseSensitive: false).hasMatch(title)) {
    return '';
  }
  return title;
}

String _dailyWorkExtractOrderTitle(AdminProgressBatch batch) {
  final payloadTitle = (batch.payloadJson['order_title'] ??
              batch.payloadJson['orderTitle'] ??
              batch.payloadJson['order_name'] ??
              batch.payloadJson['orderName'])
          ?.toString()
          .trim() ??
      '';
  if (payloadTitle.isNotEmpty) {
    final cleaned = _cleanDailyWorkOrderTitle(payloadTitle);
    if (cleaned.isNotEmpty) return cleaned;
  }
  final fromLabel = _cleanDailyWorkOrderTitle(batch.labelItemName);
  if (fromLabel.isNotEmpty) return fromLabel;

  final fromCode = _cleanDailyWorkOrderTitle(batch.labelItemCode);
  if (fromCode.isNotEmpty) return fromCode;

  final fromDesc = _cleanDailyWorkOrderTitle(batch.description);
  if (fromDesc.isNotEmpty) return fromDesc;

  return '';
}

List<DailyWorkOrderGroup> dailyWorkOrderGroups(
  Iterable<AdminProgressBatch> batches,
) {
  final groups = <String, DailyWorkOrderGroup>{};
  for (final batch in batches) {
    final orderId = batch.orderId.trim();
    final groupKey =
        orderId.isEmpty ? 'batch:${batch.batchId.trim()}' : orderId;
    final group = groups.putIfAbsent(
      groupKey,
      () => DailyWorkOrderGroup(
        key: groupKey,
        orderId: orderId.isEmpty ? '—' : orderId,
      ),
    );
    group.batches.add(batch);
    if (group.orderTitle.trim().isEmpty) {
      final title = _dailyWorkExtractOrderTitle(batch);
      if (title.isNotEmpty) {
        group.orderTitle = title;
      }
    }
  }
  return groups.values.toList(growable: false);
}

class DailyWorkOrderGroup {
  DailyWorkOrderGroup({
    required this.key,
    required this.orderId,
  });

  final String key;
  final String orderId;
  String orderTitle = '';
  final List<AdminProgressBatch> batches = [];
}

int _dailyWorkActivityUnix(AdminProgressBatch batch) {
  if (batch.completedAtUnix > 0) {
    return batch.completedAtUnix;
  }
  return batch.startedAtUnix;
}

String dailyWorkStatus(AdminProgressBatch batch) {
  final flow = batch.statusDetail.flowStatus.trim().toLowerCase();
  final wipStatus = batch.wipStatus.trim().toLowerCase();
  if (flow == 'consumed_by_next_stage' ||
      flow == 'accepted_to_stock' ||
      wipStatus == 'processed' ||
      wipStatus == 'used' ||
      wipStatus == 'consumed') {
    return 'Ishlatilgan';
  }
  if (flow == 'in_progress' ||
      wipStatus == 'in_use' ||
      wipStatus == 'in_progress' ||
      batch.statusDetail.workStatus.trim().toLowerCase() == 'paused') {
    return 'Jarayonda';
  }
  return 'Kutmoqda';
}

({int rolls, double metres, double remainder}) preparationDailyTotals(
  Iterable<PreparationCuttingJob> jobs,
) {
  var rolls = 0;
  var metres = 0.0;
  var remainder = 0.0;
  for (final job in jobs) {
    final completion = job.completion;
    if (completion == null) continue;
    rolls += completion.rolls.length;
    metres += completion.totalMetres;
    remainder += job.actualRemainder;
  }
  return (rolls: rolls, metres: metres, remainder: remainder);
}

({int rolls, BigInt? metres, BigInt netKg, BigInt wasteKg, BigInt astatka}) splitDailyTotals(
  Iterable<RawSplitResult> splits,
) {
  var rolls = 0;
  BigInt? metres = BigInt.zero;
  var netKg = BigInt.zero;
  var wasteKg = BigInt.zero;
  var astatka = BigInt.zero;
  for (final split in splits) {
    netKg += rawSplitQuantity(split.outputKg);
    wasteKg += rawSplitQuantity(split.wasteKg, allowZero: true);
    rolls += split.outputs.length;
    for (final output in split.outputs) {
      if (output.astatka case final actual?) {
        astatka += rawSplitQuantity(actual.metres);
      }
      final length = output.lengthM;
      if (length == null || length.trim().isEmpty) {
        metres = null;
      } else if (metres != null) {
        metres += rawSplitQuantity(length);
      }
    }
  }
  return (rolls: rolls, metres: metres, netKg: netKg, wasteKg: wasteKg, astatka: astatka);
}
