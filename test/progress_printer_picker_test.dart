import 'dart:convert';

import 'package:accord_mobile_v2/src/core/native_usb_printer.dart';
import 'package:accord_mobile_v2/src/features/gscale/gscale_mobile_app.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/progress_printer_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final wifi in [true, false]) {
    final mode = wifi ? 'Wi-Fi' : 'USB';
    testWidgets(
        '$mode selection is reused only while connected in the same scope',
        (tester) async {
      var connected = true;
      final paths = <String>[];
      const usb = {'printer': 'godex', 'vendorId': 1, 'productId': 2};
      const channel = MethodChannel('accord/usb_printer');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'detectPrinter');
        return connected ? usb : {...usb, 'productId': 3};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final selection = wifi
          ? PrintDeviceSelection.wifi(DiscoveredServer(
              endpoint: const ServerEndpoint(
                  host: 'print.test',
                  port: 8070,
                  baseUrl: 'http://print.test:8070'),
              handshake: ServerHandshake.fromJson({}),
              latencyMs: 1))
          : PrintDeviceSelection.offline(UsbPrinterProfile.fromMap(usb));

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        BuildContext context() => tester.element(find.byType(Scaffold));
        final picker = find.byType(ServerPickerPage);
        Future<void> choose(String? scope, {bool cancel = false}) async {
          final result = pickProgressPrinter(context(), cacheScope: scope);
          await tester.pumpAndSettle();
          expect(picker, findsOneWidget);
          Navigator.of(tester.element(picker)).pop(cancel ? null : selection);
          await tester.pumpAndSettle();
          expect((await result)?.printer, cancel ? isNull : 'godex',
              reason: paths.toString());
        }

        await choose(mode);
        await choose(null, cancel: true);
        await choose('another-user', cancel: true);
        final repeat = pickProgressPrinter(context(), cacheScope: mode);
        await tester.pumpAndSettle();
        expect(picker, findsNothing);
        expect((await repeat)?.printer, 'godex');
        connected = false;
        await choose(mode, cancel: true);
      },
          () => MockClient((request) async {
                paths.add(request.url.path);
                return http.Response(
                    jsonEncode({
                      'printer': {'connected': connected, 'kind': 'godex'}
                    }),
                    200);
              }));
      if (wifi) expect(paths, List.filled(3, '/v1/mobile/monitor/state'));
    });
  }
}
