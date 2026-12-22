import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/admin_route_session.dart';

const job = 'abcdef1234567890abcdef1234567890';
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    signInToAdminRoutes();
  });
  final request = <String, Object>{
    'from': '2026-10-13',
    'to': '2026-10-13',
    'format': 'CSV',
    'conditions': [
      {
        'workers': ['w1']
      }
    ],
    'order_ids': ['order-a']
  };

  test(
      'single worker file is requested on demand and a partial response is rejected',
      () async {
    var calls = 0;
    await http.runWithClient(() async {
      final files = await MobileApi.instance
          .prepareProductionReport(request, active: () => true);
      expect(calls, 1);
      expect(files.single.worker, 'Operator 1');
      expect(files.single.filename, 'single.zip');
      await expectLater(
          MobileApi.instance.downloadProductionReport(files.single),
          throwsFormatException);
      await expectLater(
          MobileApi.instance.downloadProductionReport(files.single),
          throwsA(isA<ProductionReportExpired>()));
    },
        () => MockClient((r) async {
              calls++;
              expect(r.headers['Authorization'], isNotEmpty);
              if (calls == 1) {
                expect(jsonDecode(r.body), request);
                return http.Response(
                    jsonEncode({
                      'id': job,
                      'status': 'ready',
                      'files': [
                        {
                          'index': 0,
                          'worker': 'Operator 1',
                          'name': 'single.zip',
                          'size': 90
                        }
                      ]
                    }),
                    200);
              }
              expect(r.url.path, endsWith('/exports/$job/files/0'));
              return http.Response('truncated', calls == 2 ? 200 : 404);
            }));
  });

  test('closing an export stops polling', () async {
    var active = true;
    await http.runWithClient(() async {
      expect(
          await MobileApi.instance
              .prepareProductionReport(request, active: () => active),
          isEmpty);
    },
        () => MockClient((r) async {
              expect(r.method, 'POST');
              active = false;
              return http.Response(
                  jsonEncode({'id': job, 'status': 'preparing'}), 202);
            }));
  });

  test('busy responses and invalid download locations are not treated as files',
      () async {
    var calls = 0;
    await http.runWithClient(() async {
      Future<List<ProductionReportFile>> prepare() => MobileApi.instance
          .prepareProductionReport(request, active: () => true);
      await expectLater(prepare(), throwsA(isA<ProductionReportBusy>()));
      await expectLater(prepare(), throwsFormatException);
    },
        () => MockClient((r) async {
              if (calls++ == 0) return http.Response('', 429);
              return http.Response(
                  jsonEncode({
                    'id': job,
                    'status': 'ready',
                    'files': [
                      {'index': 0, 'name': '../outside.zip', 'size': 100}
                    ]
                  }),
                  200);
            }));
  });
}
