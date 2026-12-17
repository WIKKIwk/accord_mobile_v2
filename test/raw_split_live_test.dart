import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/network/server_endpoint_store.dart';
import 'package:accord_mobile_v2/src/core/realtime/sequence_delta.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/features/raw_material_split/models/raw_material_split_models.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/live_ticket_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('split live sends a private cursor and applies replay before ready',
      () async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final endpoint = ServerEndpointStore.instance;
    final session = AppSession.instance;
    await endpoint.setBaseUrl('http://127.0.0.1:${server.port}');
    session.token = 'split-test';
    session.profile = const SessionProfile(
        role: UserRole.tayyorlovIshchisi,
        ref: 'worker',
        displayName: 'Worker',
        legalName: '',
        phone: '',
        avatarUrl: '');
    addTearDown(() async {
      await server.close(force: true);
      await endpoint.clearOverride();
      session.token = null;
      session.profile = null;
    });
    const cursor = {'epoch': 'run', 'scope': 'worker'};
    const frame = {...cursor, 'rev': 5, 'protocol': 'state_delta_v2'};
    final snapshot = RawSplitSnapshot.fromJson({
      ...cursor,
      'rev': 4,
      'warehouses': ['W'],
      'queue': [
        for (final id in ['a', 'b'])
          {
            'stock_id': id,
            'barcode': id,
            'warehouse': 'W',
            'item_code': 'film',
            'item_name': 'Film',
            'kg': '100',
            'width_mm': '1000',
            'micron': '20'
          },
      ],
      'history': [],
    });
    liveUpgrades(server, '/v1/mobile/raw-material-split/live', session.token!)
        .listen((request) async {
      expect(request.uri.queryParameters, containsPair('epoch', 'run'));
      expect(request.uri.queryParameters, containsPair('scope', 'worker'));
      expect(request.uri.queryParameters, containsPair('rev', '4'));
      final socket = await WebSocketTransformer.upgrade(request);
      addTearDown(() => unawaited(socket.close()));
      socket.listen((_) {});
      socket.add(jsonEncode({
        ...frame,
        'type': 'state_delta',
        'base_rev': 4,
        'patch': {
          'sequences': {
            'remove': [],
            'upsert': {},
            'edit': {
              'queue': {
                'base_len': 2,
                'base_hash': sequenceFingerprint(['a', 'b']),
                'len': 2,
                'hash': sequenceFingerprint(['b', 'a']),
                'ops': [
                  [0, 1, 1],
                  [0, 0, 1]
                ],
              },
            },
          },
        },
      }));
      socket.add(
          jsonEncode({...frame, 'type': 'state_ready', 'recovered': true}));
      socket.add(jsonEncode({...frame, 'type': 'state_resync'}));
    });
    final events = StreamIterator(MobileApi.instance.rawSplitLive(snapshot));
    addTearDown(events.cancel);
    expect(await events.moveNext(), isTrue);
    final updated = events.current;
    expect(updated.queue!.first, same(snapshot.queue!.last));
    expect(updated.revision, 5);
    expect(await events.moveNext(), isTrue);
    expect(events.current, same(updated));
    await expectLater(events.moveNext(), throwsA(isA<RawSplitResync>()));
  });
}
