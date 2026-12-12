import 'dart:convert';

import 'package:accord_mobile_v2/src/core/api/mobile_api.dart';
import 'package:accord_mobile_v2/src/core/session/state/app_session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/native_usb_printer.dart';
import 'package:accord_mobile_v2/src/core/printing/progress_printer_option.dart';
import 'package:accord_mobile_v2/src/features/production/data/wip_qr_reprint.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    resetMobileApiTestModeData();
    await TestModeController.instance.setEnabled(false);
    AppSession.instance.token = 'test-token';
  });

  tearDown(() {
    AppSession.instance.token = null;
  });

  const data = {
    'batch_id': 'batch-4',
    'qr_payload': 'qr-4',
    'apparatus': 'apparatus:default:bosma_8',
  };
  final batch = AdminProgressBatch.fromJson(data);
  const network = ProgressPrinterOption(
    server: null,
    driverUrl: 'http://printer.test/',
    printerLabel: 'Printer',
    printer: 'godex',
    printMode: 'label',
  );

  test('missing printer fails before requesting a print', () async {
    await expectLater(
        reprintWipQr(batch: batch, printer: null),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('tanlanmadi'))));
  });

  test('a network reprint submits one copy with the original QR and batch',
      () async {
    final requests = <http.Request>[];
    final result = await http.runWithClient(
      () => reprintWipQr(batch: batch, printer: network),
      () => MockClient((request) async {
        requests.add(request);
        return http.Response(jsonEncode({'ok': true, 'batch': data}), 200);
      }),
    );
    expect(result, isNull);
    final request = requests.single;
    expect(request.url.path, endsWith('/progress-qr/reprint'));
    expect(request.method, 'POST');
    expect(jsonDecode(request.body), {
      'progress_batch_id': 'batch-4',
      'qr_payload': 'qr-4',
      'driver_url': 'http://printer.test',
      'printer': 'godex',
      'print_mode': 'label',
      'print_count': 1,
    });
  });

  test('server failures keep their status and local printing requires a job',
      () async {
    Future<String?> send(ProgressPrinterOption printer, bool ok) =>
        http.runWithClient(
          () => reprintWipQr(batch: batch, printer: printer),
          () => MockClient((request) async => http.Response(
              jsonEncode({
                'ok': ok,
                'batch': data,
                'print': {'status': '  paper out  '},
              }),
              200)),
        );
    await expectLater(
        send(network, false),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', 'paper out')));
    final local = ProgressPrinterOption.offline(
        UsbPrinterProfile.fromMap({'printer': 'godex'}));
    await expectLater(
        send(local, true),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', contains('local print'))));
  });
}
