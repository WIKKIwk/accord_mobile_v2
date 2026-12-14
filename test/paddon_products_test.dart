import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/paddons/logic/paddon_products.dart';
import 'package:flutter_test/flutter_test.dart';

AdminProgressBatch _roll(
  String id, {
  String code = '',
  String name = '',
  String order = 'zakaz-120',
  double? bobina = 0.5,
  Map<String, dynamic> payload = const {},
}) =>
    AdminProgressBatch.fromJson({
      'batch_id': id,
      'apparatus': 'apparatus:default:asset-010',
      'order_id': order,
      'label_item_code': code,
      'label_item_name': name,
      'finished_goods_kg': 10.000001,
      'bobina_kg': bobina,
      'payload_json': {'order_title': 'Combo', ...payload},
    });

void main() {
  test(
      'single-lane output resolves the actual product without splitting a mixed roll',
      () {
    const green = {
      'item_code': 'G',
      'product': 'Green',
      'order_number': '120/1',
    };
    final cut = _roll('cut', payload: {
      'layout_lanes': [green],
    });
    expect(
        paddonProduct(cut), (name: 'Green', code: 'G', orderNumber: '120/1'));
    final mixed = _roll('mixed', payload: {
      'layout_lanes': [
        green,
        {'item_code': 'R', 'product': 'Red'}
      ],
    });
    expect(paddonProduct(mixed).name, 'Combo');
  });

  test(
      'physical rolls count once and different SKUs with the same name stay separate',
      () {
    final first = _roll('roll-1', code: 'G', name: 'Robi');
    final totals = paddonProductTotals([
      first,
      _roll('roll-2', code: 'R', name: 'Robi'),
      _roll('roll-3', code: 'G', name: 'Robi', order: 'zakaz-201'),
      first,
    ]);
    expect(totals.length, 2);
    expect(totals.first.product.code, 'G');
    expect(totals.first.rolls, 2);
    expect(totals.first.netUnits, 19000002);
    expect(totals.last.product.code, 'R');
    expect(totals.last.netUnits, 9500001);
  });

  test('missing tare makes only that product unknown even after a known roll',
      () {
    final totals = paddonProductTotals([
      _roll('1', code: 'A', bobina: null),
      _roll('2', code: 'A'),
      _roll('3', code: 'B', bobina: null, payload: {
        'include_bobina_in_net': true,
        'gross_qty': 12.125,
      }),
    ]);
    expect(totals.first.rolls, 2);
    expect(totals.first.netUnits, isNull);
    expect(totals.last.netUnits, 12125000);
  });
}
