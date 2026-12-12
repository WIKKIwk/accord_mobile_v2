class DiscoveredServer {
  const DiscoveredServer({
    required this.endpoint,
    required this.handshake,
    required this.latencyMs,
  });

  final ServerEndpoint endpoint;
  final ServerHandshake handshake;
  final int latencyMs;

  String get discoveryKey {
    final ref = handshake.serverRef.trim().toLowerCase();
    final name = handshake.serverName.trim().toLowerCase();
    if (ref.isNotEmpty && ref != 'unknown' && ref != 'legacy-healthz') {
      return '$ref|$name';
    }
    return endpoint.label.toLowerCase();
  }
}

String driverUrlForRs(DiscoveredServer server) {
  final ref = server.handshake.serverRef.trim().toLowerCase();
  final name = server.handshake.serverName.trim().toLowerCase();
  if (ref == '5070' || name == 'rp-scale-5070') {
    return 'http://100.117.62.18:39117';
  }
  if (ref == 'rp-scale-godex-2' || name == 'rp-scale-godex-2') {
    return 'http://100.117.62.18:${server.endpoint.port}';
  }
  return server.endpoint.baseUrl;
}

String printTargetLabel(DiscoveredServer server) {
  final ref = server.handshake.serverRef.trim();
  final name = server.handshake.serverName.trim();
  final serverName = ref.isNotEmpty && ref != 'unknown' ? ref : name;
  final label = serverName.isEmpty ? server.endpoint.label : serverName;
  return '$label @ ${server.endpoint.port}';
}

class ServerEndpoint {
  const ServerEndpoint({
    required this.host,
    required this.port,
    required this.baseUrl,
  });

  final String host;
  final int port;
  final String baseUrl;

  String get label => '$host:$port';
}

class ServerHandshake {
  const ServerHandshake({
    required this.serverName,
    required this.displayName,
    required this.role,
    required this.serverRef,
    this.printActivity = const PrinterServerActivity.idle(),
  });

  factory ServerHandshake.fromJson(Map<String, dynamic> json) {
    final activityJson =
        (json['print_activity'] as Map?)?.cast<String, dynamic>();
    final activity = activityJson == null
        ? PrinterServerActivity.fromBusyFlag(json['busy'])
        : PrinterServerActivity.fromJson(activityJson);
    return ServerHandshake(
      serverName: printerStatusText(json['server_name'], fallback: 'gscale-zebra'),
      displayName: printerStatusText(json['display_name'], fallback: 'Operator'),
      role: printerStatusText(json['role'], fallback: 'operator'),
      serverRef: printerStatusText(json['server_ref'], fallback: 'unknown'),
      printActivity: activity,
    );
  }

  final String serverName;
  final String displayName;
  final String role;
  final String serverRef;
  final PrinterServerActivity printActivity;

  bool get isBusy => printActivity.busy;
}

class PrinterServerActivity {
  const PrinterServerActivity({
    required this.busy,
    required this.status,
    required this.label,
    required this.detail,
    required this.itemCode,
    required this.itemName,
    required this.printer,
  });

  const PrinterServerActivity.idle()
      : busy = false,
        status = 'idle',
        label = "Bo'sh",
        detail = '',
        itemCode = '',
        itemName = '',
        printer = '';

  factory PrinterServerActivity.fromBusyFlag(Object? value) {
    final busy = printerStatusFlag(value);
    if (!busy) {
      return const PrinterServerActivity.idle();
    }
    return const PrinterServerActivity(
      busy: true,
      status: 'printing',
      label: 'Band',
      detail: "Printer server boshqa mobile print so'rovi bilan band.",
      itemCode: '',
      itemName: '',
      printer: '',
    );
  }

  factory PrinterServerActivity.fromJson(Map<String, dynamic> json) {
    final busy = printerStatusFlag(json['busy']);
    if (!busy) {
      return const PrinterServerActivity.idle();
    }
    return PrinterServerActivity(
      busy: true,
      status: printerStatusText(json['status'], fallback: 'printing'),
      label: printerStatusText(json['label'], fallback: 'Band'),
      detail: printerStatusText(
        json['detail'],
        fallback: "Printer server boshqa mobile print so'rovi bilan band.",
      ),
      itemCode: printerStatusText(json['item_code']),
      itemName: printerStatusText(json['item_name']),
      printer: printerStatusText(json['printer']),
    );
  }

  final bool busy;
  final String status;
  final String label;
  final String detail;
  final String itemCode;
  final String itemName;
  final String printer;

  String get displayDetail {
    if (!busy) {
      return '';
    }
    final item = itemName.trim().isNotEmpty ? itemName : itemCode;
    if (item.trim().isNotEmpty) {
      return 'Band: $item print qilinyapti';
    }
    return detail.trim().isEmpty
        ? 'Band: boshqa mobile print qilmoqda'
        : detail;
  }
}

bool printerStatusFlag(Object? value) {
  if (value is bool) {
    return value;
  }
  final text = printerStatusText(value).toLowerCase();
  return text == 'true' || text == '1' || text == 'yes';
}

String printerStatusText(Object? value, {String fallback = ''}) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) {
    return fallback;
  }
  return text;
}
