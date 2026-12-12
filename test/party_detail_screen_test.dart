import 'dart:convert';

import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/features/directory/presentation/party/party_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final canManage in [true, false]) {
    test('customer actions honor directory access ($canManage)', () {
      final profile = PartyDetailScreen.customer(
        partyRef: 'customer',
        canManage: canManage,
      );
      expect(profile.partyRef, 'customer');
      expect(profile.title, 'Customer');
      expect(profile.profileSubtitle, 'Haridor profili');
      expect(profile.customerManagementEnabled, canManage);
      expect(profile.itemManagementEnabled, canManage);
      expect(profile.removeEnabled, canManage);
      expect(profile.isMaterialTaminotchi, isFalse);
      expect(profile.detailLoader, isNull);
      expect(profile.phoneUpdater, isNull);
      expect(profile.codeRegenerator, isNull);
    });

    test('material supplier keeps dedicated actions and access ($canManage)',
        () {
      final profile = PartyDetailScreen.materialSupplier(
        partyRef: 'material',
        canManage: canManage,
      );
      expect(profile.partyRef, 'material');
      expect(profile.title, 'Material taminotchisi');
      expect(profile.profileSubtitle, 'Material ta’minotchisi profili');
      expect(profile.isMaterialTaminotchi, isTrue);
      expect(profile.customerManagementEnabled, canManage);
      expect(profile.itemManagementEnabled, isFalse);
      expect(profile.removeEnabled, isFalse);
    });
  }

  test(
      'supplier profile actions use the material endpoints and party reference',
      () async {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.token = 'test-token';
    addTearDown(AppSession.instance.clear);
    final requests = <http.Request>[];
    final profile =
        PartyDetailScreen.materialSupplier(partyRef: 'MAT-01', canManage: true);
    await http.runWithClient(() async {
      await profile.detailLoader!(profile.partyRef);
      await profile.phoneUpdater!(ref: profile.partyRef, phone: '123');
      await profile.codeRegenerator!(profile.partyRef);
    },
        () => MockClient((request) async {
              requests.add(request);
              return http.Response(
                  jsonEncode({
                    'ref': profile.partyRef,
                    'assigned_item_groups': [],
                    'assigned_warehouses': [],
                  }),
                  200);
            }));
    expect(requests.map((request) => '${request.method} ${request.url.path}'), [
      'GET /v1/mobile/admin/material-taminotchilar/detail',
      'PUT /v1/mobile/admin/material-taminotchilar/phone',
      'POST /v1/mobile/admin/material-taminotchilar/code/regenerate',
    ]);
    expect(requests.map((request) => request.url.queryParameters['ref']),
        everyElement('MAT-01'));
    expect(jsonDecode(requests[1].body), {'phone': '123'});
  });

  test('chat and directory can supply a custom profile title', () {
    expect(
        const PartyDetailScreen.customer(
          partyRef: '1',
          title: 'Haridor',
          canManage: true,
        ).title,
        'Haridor');
    expect(
        PartyDetailScreen.materialSupplier(
          partyRef: '2',
          title: 'Ta’minot',
          canManage: false,
        ).title,
        'Ta’minot');
  });
}
