import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:flutter_test/flutter_test.dart';

// PreparedDelta frames from the ERP test
// admin_and_worker_send_the_same_compact_move_and_state_change.
const _states = """
  {"remove":[],"scopes":{"apparatus:default:press":{
    "remove":[], "upsert":{"order-000031":"in_progress"}
  }}}
""";

const _sequences = """
  {"remove":[],"upsert":{},"edit":{"apparatus:default:press":{
    "base_hash":"a5d10d5e2fa29a29", "base_len":32,
    "hash":"ac4eaf17e1048651", "len":32, "ops":[[0,31,1],[0,0,31]]
  }}}
""";

String _frame(bool worker) => """
  {
    "base_rev":10, "rev":11, "epoch":"epoch", "scope":"scope",
    "ok":true, "protocol":"state_delta_v2", "type":"state_delta",
    "patch":{
      "queue_states":$_states,
      "sequences":$_sequences
      ${worker ? ',"worker_display_states":$_states' : ''}
    }
  }
""";

const _station = 'apparatus:default:press';
const _moved = 'order-000031';

void main() {
  for (final worker in [false, true]) {
    test(
        'ERP ${worker ? 'worker' : 'admin'} move and state apply together once',
        () {
      final ids =
          List.generate(32, (i) => 'order-${i.toString().padLeft(6, '0')}');
      final before = AdminApparatusQueueSnapshot(
        epoch: 'epoch',
        scope: 'scope',
        revision: 10,
        projection: worker ? workerOrderListProjection : '',
        sequences: {_station: ids},
        visibleOrderIds: const {
          _station: [_moved]
        },
        queueStates: const {
          _station: {_moved: 'pending'}
        },
        workerListRows: {
          if (worker)
            _moved: const WorkerOrderListRow(
              id: _moved,
              code: '31',
              title: 'Item',
              customerName: 'Customer',
              imageId: '',
            ),
        },
        workerDisplayStates: {
          if (worker) _station: const {_moved: 'pending'},
        },
        queuePolicies: const {},
        orderControls: const {},
      );
      before.validateContract();
      // --dart-define can replay the ERP test's captured JSON directly.
      final captured = worker
          ? const String.fromEnvironment('ERP_WORKER_FRAME')
          : const String.fromEnvironment('ERP_ADMIN_FRAME');
      final wire = jsonDecode(captured.isEmpty ? _frame(worker) : captured)
          as Map<String, dynamic>;
      expect(wire, jsonDecode(_frame(worker)));
      final delta = AdminProductionMapLiveStateDelta.fromJson(wire);
      final after = delta.applyTo(before);
      expect(after.revision, 11);
      expect(after.sequences[_station], [_moved, ...ids.take(31)]);
      expect(after.queueStates[_station]![_moved], 'in_progress');
      if (worker) {
        expect(after.workerDisplayStates[_station]![_moved], 'in_progress');
        expect(after.maps, isEmpty);
      }
      expect(() => delta.applyTo(after), throwsA(isA<MobileApiException>()));
      wire['patch']['queue_states']['scopes'][_station]['remove'] = [null];
      expect(
          () => AdminProductionMapLiveStateDelta.fromJson(wire).applyTo(before),
          throwsA(isA<MobileApiException>()));
      expect(before.sequences[_station]!.last, _moved);
      expect(before.queueStates[_station]![_moved], 'pending');
      expect(before.revision, 10);
    });
  }
}
