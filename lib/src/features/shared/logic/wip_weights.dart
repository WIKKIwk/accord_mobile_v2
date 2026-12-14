import '../../../core/api/mobile_api.dart';

/// Kilograms in millionths, matching ERP precision for individual rolls and totals.
({int? gross, int? bobina, int? net}) wipWeightUnits(AdminProgressBatch batch) {
  final rawGross = batch.payloadJson['gross_qty'];
  // Use the same measured gross and unknown-tare semantics as the backend.
  final gross = _weightUnits(rawGross == null
      ? batch.finishedGoodsKg
      : rawGross is num
          ? rawGross.toDouble()
          : null);
  final bobina = _weightUnits(batch.bobinaKg);
  final net = gross == null || gross <= 0
      ? null
      : batch.payloadJson['include_bobina_in_net'] == true
          ? gross
          : bobina != null && bobina <= gross
              ? gross - bobina
              : null;
  return (gross: gross, bobina: bobina, net: net);
}

int? _weightUnits(double? value) {
  if (value == null || !value.isFinite || value < 0 || value >= 1e12) {
    return null;
  }
  return (value * 1000000).round();
}
