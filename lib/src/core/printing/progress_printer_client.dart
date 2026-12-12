import 'dart:convert';

import 'package:http/http.dart' as http;

import 'printer_server.dart';
import 'progress_printer_option.dart';

Future<ProgressPrinterOption?> loadConnectedProgressPrinter(
  DiscoveredServer server, {
  http.Client? client,
}) async {
  final httpClient = client ?? http.Client();
  try {
    final response = await httpClient
        .get(Uri.parse('${server.endpoint.baseUrl}/v1/mobile/monitor/state'))
        .timeout(const Duration(seconds: 2));
    if (response.statusCode < 200 || response.statusCode > 299) {
      return null;
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final printerRaw = (payload['printer'] as Map?)?.cast<String, dynamic>() ??
        ((payload['state'] as Map?)?['printer'] as Map?)
            ?.cast<String, dynamic>();
    if (printerRaw == null) {
      return null;
    }
    final connected =
        _jsonBool(printerRaw['connected']) || _jsonBool(printerRaw['ok']);
    if (!connected) {
      return null;
    }
    final kind = printerStatusText(printerRaw['kind'], fallback: 'printer');
    return ProgressPrinterOption(
      server: server,
      driverUrl: driverUrlForRs(server).replaceFirst(RegExp(r'/+$'), ''),
      printerLabel: printerStatusText(printerRaw['label'], fallback: kind),
      printer: kind,
      printMode: kind.trim().toLowerCase() == 'godex' ? 'label' : 'rfid',
    );
  } catch (_) {
    return null;
  } finally {
    if (client == null) {
      httpClient.close();
    }
  }
}

bool _jsonBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }
  return false;
}
