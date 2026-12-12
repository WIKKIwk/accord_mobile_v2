import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/features/production/logic/opening_wip.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = 'apparatus:default:asset-001';
const _b = 'apparatus:default:asset-002';

AdminOpeningWipRecord _record(
  String source, {
  String entry = '',
  String status = 'active',
  List<String> batches = const ['waiting'],
}) =>
    AdminOpeningWipRecord.fromJson({
      'intake': {
        'source_apparatus': source,
        'entry_apparatus': entry,
        'status': status
      },
      'batches': [
        for (final state in batches) {'batch_id': state, 'wip_status': state},
      ],
    });

void main() {
  test('apparatus selection falls back to a valid entry id only', () {
    expect(openingWipSourceApparatus(_record(_a, entry: _b)), _a);
    expect(openingWipSourceApparatus(_record('label', entry: _b)), _b);
    expect(openingWipSourceApparatus(_record('label', entry: 'name')), isEmpty);
  });

  test('active records, batch rows and filter choices agree', () {
    final first = _record(_b, batches: ['void', 'waiting']);
    final second = _record(_a);
    final records = [
      first,
      _record(_a, status: 'CANCELLED'),
      _record(_b, batches: ['VOID']),
      _record(_a, batches: []),
      second,
    ];
    expect(activeOpeningWipRecords(records), [first, second]);
    expect(openingWipApparatusOptions(records), [_a, _b]);
    final entries = openingWipBatchEntries(records, '');
    expect(entries.map((e) => e.record), [first, second]);
    expect(entries.first.batch.batchId, 'waiting');
    expect(openingWipBatchEntries(records, ' $_a ').single.record, second);
  });

  test('deletion requires a waiting batch untouched by sessions or apparatus',
      () {
    AdminOpeningWipBatch batch(Map<String, String> values) =>
        AdminOpeningWipBatch.fromJson({'wip_status': 'waiting', ...values});
    expect(openingWipBatchCanDelete(batch({})), isTrue);
    for (final key in [
      'used_by_session_id',
      'used_by_apparatus',
      'processed_by_session_id',
      'processed_by_apparatus',
    ]) {
      expect(openingWipBatchCanDelete(batch({key: 'X'})), isFalse, reason: key);
    }
    expect(openingWipBatchCanDelete(batch({'wip_status': 'void'})), isFalse);
  });

  test('an order that could not be resolved has no available source stages',
      () {
    expect(openingWipOrderForId(const [], 'missing'), isNull);
    expect(openingWipSourceStages(null, const {}), isEmpty);
  });
}
