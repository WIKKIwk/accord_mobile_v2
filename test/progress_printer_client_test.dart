import 'dart:convert';

import 'package:accord_mobile_v2/src/core/printing/printer_server.dart';
import 'package:accord_mobile_v2/src/core/printing/progress_printer_client.dart';
import 'package:accord_mobile_v2/src/core/print_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const server = DiscoveredServer(
    endpoint: ServerEndpoint(
      host: 'print.test',
      port: 8070,
      baseUrl: 'https://print.test:8070',
    ),
    handshake: ServerHandshake(
      serverName: 'local',
      displayName: 'Local printer',
      role: 'printer',
      serverRef: 'device-1',
    ),
    latencyMs: 3,
  );

  test('monitor accepts nested connected state and keeps the printer identity',
      () async {
    http.Request? sent;
    final client = MockClient((request) async {
      sent = request;
      return http.Response(
          jsonEncode({
            'state': {
              'printer': {'ok': ' YeS ', 'kind': 'GoDEX', 'label': '  Store  '},
            },
          }),
          200);
    });
    addTearDown(client.close);
    final printer = await loadConnectedProgressPrinter(server, client: client);
    expect(sent!.method, 'GET');
    expect(sent!.url.toString(),
        'https://print.test:8070/v1/mobile/monitor/state');
    expect(printer!.printerLabel, 'Store');
    expect(printer.server, same(server));
    expect(printer.driverUrl, server.endpoint.baseUrl);
    expect(printer.printMode, 'label');
    expect(printer.transport, PrintTransport.wifi);
  });

  test('top-level status takes priority and falls back to the printer kind',
      () async {
    final client = MockClient((_) async => http.Response(
        jsonEncode({
          'printer': {'connected': 2, 'kind': 'Zebra', 'label': ''},
          'state': {
            'printer': {'connected': false}
          },
        }),
        200));
    addTearDown(client.close);
    final printer = await loadConnectedProgressPrinter(server, client: client);
    expect(printer!.printerLabel, 'Zebra');
    expect(printer.printMode, 'rfid');
  });

  test('disconnected, missing and malformed replies do not select a device',
      () async {
    for (final response in [
      http.Response('{"printer":{"connected":false}}', 200),
      http.Response('{"printer":{"ok":true}}', 503),
      http.Response('{}', 200),
      http.Response('not JSON', 200),
    ]) {
      final client = MockClient((_) async => response);
      addTearDown(client.close);
      expect(
          await loadConnectedProgressPrinter(server, client: client), isNull);
    }
  });
}
