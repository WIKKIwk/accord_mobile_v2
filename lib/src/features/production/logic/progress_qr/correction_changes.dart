part of 'progress_qr_passport.dart';

/// The passport merges matching lengths. The detailed timeline retains each
/// changed field, its original units and its ungrouped numeric value.
enum ProgressQrChangeView { passport, timeline }

List<ProgressQrPassportChange> progressQrCorrectionChanges(
  AdminProgressBatchCorrectionRecord correction, {
  AppLocalizations? l10n,
  ProgressQrChangeView view = ProgressQrChangeView.passport,
}) {
  const fields = <String>[
    'produced_qty',
    'uom',
    'diameter',
    'return_ink_kg',
    'lamination_print_leftover_rolls',
    'lamination_film_leftover_rolls',
    'rezka_bosma_waste',
    'rezka_lamination_waste',
    'rezka_edge_waste',
    'total_waste',
    'finished_goods_kg',
    'bobina_kg',
    'finished_goods_meter',
    'description',
  ];
  final timeline = view == ProgressQrChangeView.timeline;
  final matchingLength = !timeline && _passportMatchingLengthChange(correction);
  return [
    for (final field in fields)
      if (!(matchingLength && field == 'finished_goods_meter') &&
          !_sameValue(
            correction.oldValues[field],
            correction.newValues[field],
          ))
        ProgressQrPassportChange(
          label: matchingLength && field == 'produced_qty'
              ? _passportText(l10n, 'worker.qr.history.shared_length',
                  'Metraj (ishlab chiqarilgan va tayyor)')
              : _fieldLabel(field, timeline: timeline, l10n: l10n),
          before: _correctionValue(
            field,
            correction.oldValues[field],
            correction.oldValues,
            timeline: timeline,
            l10n: l10n,
          ),
          after: _correctionValue(
            field,
            correction.newValues[field],
            correction.newValues,
            timeline: timeline,
            l10n: l10n,
          ),
        ),
  ];
}

bool _sameValue(Object? before, Object? after) {
  if (before is num && after is num) {
    return before.toDouble() == after.toDouble();
  }
  return before?.toString().trim() == after?.toString().trim();
}

String _fieldLabel(String field,
    {required bool timeline, AppLocalizations? l10n}) {
  final key = switch (field) {
    'produced_qty' => 'worker.qr.passport.produced_quantity',
    'uom' => 'worker.qr.passport.unit',
    'diameter' => 'worker.qr.passport.diameter',
    'return_ink_kg' => 'worker.qr.passport.returned_ink',
    'lamination_print_leftover_rolls' =>
      'worker.qr.passport.returned_print_rolls',
    'lamination_film_leftover_rolls' =>
      'worker.qr.passport.returned_film_rolls',
    'rezka_bosma_waste' => 'worker.qr.passport.print_waste',
    'rezka_lamination_waste' => 'worker.qr.passport.lamination_waste',
    'rezka_edge_waste' => 'worker.qr.passport.edge_waste',
    'total_waste' => 'worker.progress.qty.waste',
    'finished_goods_kg' => 'worker.qr.passport.finished_weight',
    'bobina_kg' => 'worker.qr.passport.bobbin_weight',
    'finished_goods_meter' => 'worker.qr.passport.finished_length',
    'description' => 'worker.wip.info.note',
    _ => null,
  };
  if (key == null) {
    return field;
  }
  return _passportText(
      l10n, key, _fieldLabelFallback(field, timeline: timeline));
}

String _correctionValue(
  String field,
  Object? value,
  Map<String, dynamic> values, {
  required bool timeline,
  AppLocalizations? l10n,
}) {
  if (value == null || value.toString().trim().isEmpty) {
    return _passportText(
      l10n,
      'worker.qr.report.not_entered',
      'kiritilmagan',
    );
  }
  if (value is num) {
    final unit = switch (field) {
      'produced_qty' => values['uom']?.toString().trim() ?? '',
      'lamination_print_leftover_rolls' ||
      'lamination_film_leftover_rolls' =>
        timeline ? 'rulon' : 'ta',
      'finished_goods_meter' => timeline ? 'm' : 'metr',
      'diameter' => 'mm',
      'return_ink_kg' ||
      'rezka_bosma_waste' ||
      'rezka_lamination_waste' ||
      'rezka_edge_waste' ||
      'total_waste' ||
      'finished_goods_kg' ||
      'bobina_kg' =>
        'kg',
      _ => '',
    };
    if (timeline) {
      return formatQuantityWithUnit(
        value.toDouble(),
        unit,
        trimTrailingZeros: true,
      );
    }
    return progressQrReadableQuantity(value.toDouble(), unit);
  }
  return !timeline && field == 'description'
      ? _passportReadableText(value.toString())
      : value.toString().trim();
}

String _fieldLabelFallback(String field, {required bool timeline}) {
  return switch (field) {
    'produced_qty' => 'Ishlab chiqarilgan miqdor',
    'uom' => 'O‘lchov birligi',
    'diameter' => 'Diametr',
    'return_ink_kg' => 'Qaytgan bo‘yoq',
    'lamination_print_leftover_rolls' => 'Qaytgan bosma rulon',
    'lamination_film_leftover_rolls' => 'Qaytgan plyonka rulon',
    'rezka_bosma_waste' =>
      timeline ? 'Rezka bosma chiqindisi' : 'Bosma chiqindisi',
    'rezka_lamination_waste' =>
      timeline ? 'Rezka laminatsiya chiqindisi' : 'Laminatsiya chiqindisi',
    'rezka_edge_waste' =>
      timeline ? 'Rezka chet chiqindisi' : 'Chet chiqindisi',
    'total_waste' => 'Jami chiqindi',
    'finished_goods_kg' => 'Tayyor mahsulot og‘irligi',
    'bobina_kg' => timeline ? 'Bobina og‘irligi' : 'Babina og‘irligi',
    'finished_goods_meter' =>
      timeline ? 'Tayyor mahsulot uzunligi' : 'Tayyor mahsulot metraji',
    'description' => 'Izoh',
    _ => field,
  };
}
