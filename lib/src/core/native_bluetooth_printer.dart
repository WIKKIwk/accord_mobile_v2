import 'package:flutter/services.dart';

import 'formatters/date_time_formatters.dart';
import 'native_usb_printer.dart';
import 'printing/material_data_matrix.dart';
import 'printing/progress_bluetooth_layout.dart';

class NativeBluetoothPrinter {
  const NativeBluetoothPrinter._();

  static const MethodChannel _channel = MethodChannel(
    'accord/bluetooth_printer',
  );
  static const EventChannel _discoveryChannel = EventChannel(
    'accord/bluetooth_printer/discovery',
  );
  static int _discoverySession = 0;

  static Future<List<BluetoothPrinterProfile>> pairedPrinters() async {
    final raw = await _channel.invokeListMethod<Object?>('pairedPrinters');
    return [
      for (final entry in raw ?? const <Object?>[])
        if (entry is Map)
          BluetoothPrinterProfile.fromMap(
            entry.map<String, Object?>(
              (key, value) => MapEntry(key.toString(), value),
            ),
          ),
    ];
  }

  static Stream<BluetoothPrinterScanEvent> discoverPrinters() {
    final session = ++_discoverySession;
    return _discoveryChannel.receiveBroadcastStream(session).map(
          BluetoothPrinterScanEvent.fromMap,
        );
  }

  static Future<Map<String, Object?>> printLabel(
    UsbRpsPrintRequest request, {
    required BluetoothPrinterProfile printer,
    bool qrCode = false,
  }) async {
    final rawMaterialPaddon = request.isPaddonCodeLabel &&
        request.epc.trim().toLowerCase().startsWith('raw-material-paddon:');
    final useDataMatrix = !qrCode &&
        !rawMaterialPaddon &&
        (request.isProgressLabel ||
            request.isPaddonCodeLabel ||
            request.isQolipCodeLabel ||
            request.isQolipCellLabel ||
            request.isMaterialProductLabel);
    final raw = await _channel.invokeMapMethod<String, Object?>(
      'printLabel',
      {
        ..._bluetoothLabelPayload(request,
            rawMaterialPaddon: rawMaterialPaddon),
        'mac_address': printer.address,
        if (useDataMatrix) ...{
          'material_data_matrix': true,
          'material_data_matrix_bars': materialDataMatrixBars(request.epc),
        },
      },
    );
    return raw ?? const {};
  }
}

Map<String, Object> _bluetoothLabelPayload(
  UsbRpsPrintRequest request, {
  required bool rawMaterialPaddon,
}) {
  final payload = request.toJson();
  if (request.isPaddonCodeLabel &&
      request.epc.trim().startsWith('qolip-paddon:')) {
    payload['epc'] = request.epc.trim();
  }
  if (request.isProgressLabel && request.completedAtUnix > 0) {
    payload['completed_at_label'] =
        formatUnixSecondsLocalDateTime(request.completedAtUnix);
  }
  if (request.isPaddonCodeLabel && request.paddonLabelLines.isNotEmpty) {
    final lines = request.paddonLabelLines
        .map((line) => bluetoothPrinterText(line.replaceAll('—', '-')))
        .toList();
    payload['paddon_label_lines'] = lines;
    if (rawMaterialPaddon) {
      payload['progress_lines'] = _materialPaddonPrintLines(lines);
      payload['progress_code_y'] = 198;
    }
  }
  for (final key in const <String>[
    'item_code',
    'item_name',
    'order_code',
    'apparatus',
    'warehouse',
    'unit',
    'executor_name',
    'customer_name',
    'manufacturer_name',
    'qolip_color',
    'progress_unit',
  ]) {
    final value = payload[key];
    if (value is String) {
      final displayValue =
          key == 'qolip_color' ? qolipColorDisplayName(value) : value;
      payload[key] = bluetoothPrinterText(displayValue);
    }
  }
  if (request.isProgressLabel) {
    payload['apparatus_display_name'] =
        bluetoothPrinterText(request.apparatusDisplayName);
    final layout = buildBluetoothProgressLayout(payload);
    payload['progress_lines'] = layout.lines;
    payload['progress_code_y'] = layout.codeY;
    payload['progress_code_x'] = layout.codeX;
  }
  if (request.isMaterialProductLabel) {
    final lotNumber = bluetoothPrinterText(request.materialLotNumber);
    if (lotNumber.isNotEmpty) {
      payload['material_lot_number'] = lotNumber;
    }
    final itemName = payload['item_name']?.toString() ?? '';
    final sourceName = itemName.isEmpty ? request.itemCode : itemName;
    // Faqat homashyo rezkachisi split chiqishlari (progressUnit='m')
    // HOMASHYO tartibiga o'tadi. Uzunliksiz generic material_product
    // (GScale/admin qayta chop etish, progressUnit='') eski MAHSULOT
    // ko'rinishida qoladi.
    final isSplit = request.progressUnit.trim().toLowerCase() == 'm';
    payload['material_name_lines'] = isSplit
        ? bluetoothMaterialSplitNameLines(sourceName)
        : bluetoothMaterialProductNameLines(sourceName);
  }
  return payload;
}

List<Map<String, Object>> _materialPaddonPrintLines(List<String> fields) {
  // Match the worker's 560 x 400 dot label and keep the QR area clear.
  const largeColumns = 31;
  const smallColumns = 63;
  final output = <Map<String, Object>>[
    {'text': fields.first, 'y': 12, 'font': 'large', 'char_width': 16},
  ];
  var y = 42;
  for (final field in fields.skip(1)) {
    final wide = field.length <= largeColumns;
    final lines =
        _wrapBluetoothLabelText(field, wide ? largeColumns : smallColumns);
    for (final (index, line) in lines.take(2).indexed) {
      final truncated = index == 1 && lines.length > 2;
      output.add({
        'text': truncated
            ? '${line.length > 60 ? line.substring(0, 60) : line}...'
            : line,
        'y': y,
        'font': wide ? 'medium' : 'small',
        'char_width': wide ? 16 : 8,
      });
      y += wide ? 20 : 14;
    }
    y += 3;
  }
  return output;
}

List<String> bluetoothMaterialSplitNameLines(String itemName) {
  const lineWidth = 24;
  final productName = bluetoothPrinterText(itemName);
  final title = bluetoothPrinterText(
    'HOMASHYO: ${productName.isEmpty ? '-' : productName}',
  );
  return _wrapBluetoothLabelText(title, lineWidth);
}

List<String> bluetoothMaterialProductNameLines(String itemName) {
  const lineWidth = 28;
  final productName = bluetoothPrinterText(itemName);
  final title = bluetoothPrinterText(
    'MAHSULOT: ${productName.isEmpty ? '-' : productName}',
  );
  return _wrapBluetoothLabelText(title, lineWidth);
}

List<String> _wrapBluetoothLabelText(String value, int width) {
  final lines = <String>[];
  var current = '';
  for (final word
      in value.split(RegExp(r'\s+')).where((word) => word.isNotEmpty)) {
    var rest = word;
    while (rest.length > width) {
      if (current.isNotEmpty) {
        lines.add(current);
        current = '';
      }
      lines.add(rest.substring(0, width));
      rest = rest.substring(width);
    }
    final candidate = current.isEmpty ? rest : '$current $rest';
    if (candidate.length <= width) {
      current = candidate;
    } else {
      lines.add(current);
      current = rest;
    }
  }
  if (current.isNotEmpty) {
    lines.add(current);
  }
  return lines;
}

/// XP-P323B's built-in TSPL fonts are ASCII-oriented. Keep the Bluetooth
/// payload printable even when the source item name is Uzbek Cyrillic.
String bluetoothPrinterText(String value) {
  final normalized = value
      .replaceAll('‘', "'")
      .replaceAll('’', "'")
      .replaceAll('ʼ', "'")
      .replaceAll('ʻ', "'")
      .replaceAll('`', "'")
      .replaceAll('"', "'")
      .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
      .trim()
      .toUpperCase();
  final out = StringBuffer();
  for (final rune in normalized.runes) {
    final character = String.fromCharCode(rune);
    out.write(switch (character) {
      'А' => 'A',
      'Б' => 'B',
      'В' => 'V',
      'Г' => 'G',
      'Ғ' => "G'",
      'Д' => 'D',
      'Е' => 'E',
      'Ё' => 'YO',
      'Ж' => 'J',
      'З' => 'Z',
      'И' => 'I',
      'Й' => 'Y',
      'К' => 'K',
      'Қ' => 'Q',
      'Л' => 'L',
      'М' => 'M',
      'Н' => 'N',
      'О' => 'O',
      'П' => 'P',
      'Р' => 'R',
      'С' => 'S',
      'Т' => 'T',
      'У' => 'U',
      'Ў' => "O'",
      'Ф' => 'F',
      'Х' => 'X',
      'Ҳ' => 'H',
      'Ц' => 'TS',
      'Ч' => 'CH',
      'Ш' => 'SH',
      'Щ' => 'SHCH',
      'Ъ' || 'Ь' => '',
      'Ы' => 'Y',
      'Э' => 'E',
      'Ю' => 'YU',
      'Я' => 'YA',
      'Ә' => 'A',
      'Ҷ' => 'J',
      'Җ' => 'J',
      'Ҡ' => 'Q',
      'Ң' => 'N',
      'Ө' => 'O',
      'Ү' || 'Ұ' => 'U',
      'Һ' => 'H',
      'І' || 'Ї' => 'I',
      'Є' => 'E',
      'Ґ' => 'G',
      'Ӣ' => 'I',
      'Ӯ' => 'U',
      _ => rune >= 0x20 && rune <= 0x7e ? character : '?',
    });
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ');
}

class BluetoothPrinterScanEvent {
  const BluetoothPrinterScanEvent({this.printer, this.completed = false});

  const BluetoothPrinterScanEvent.completed()
      : printer = null,
        completed = true;

  final BluetoothPrinterProfile? printer;
  final bool completed;

  factory BluetoothPrinterScanEvent.fromMap(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Bluetooth printer scan event is invalid');
    }
    final map = raw.map<String, Object?>(
      (key, value) => MapEntry(key.toString(), value),
    );
    if (map['type']?.toString() == 'complete') {
      return const BluetoothPrinterScanEvent.completed();
    }
    if (map['type']?.toString() == 'printer') {
      return BluetoothPrinterScanEvent(
        printer: BluetoothPrinterProfile.fromMap(map),
      );
    }
    throw const FormatException('Bluetooth printer scan event type is invalid');
  }
}

class BluetoothPrinterProfile {
  const BluetoothPrinterProfile({
    required this.name,
    required this.address,
  });

  factory BluetoothPrinterProfile.fromMap(Map<String, Object?> map) {
    return BluetoothPrinterProfile(
      name: map['name']?.toString().trim() ?? '',
      address: map['address']?.toString().trim() ?? '',
    );
  }

  final String name;
  final String address;

  String get printer => 'xp-p323b';
  String get printMode => 'label';

  String get displayName {
    final cleanName = name.trim();
    return cleanName.isEmpty ? 'XP-P323B' : cleanName;
  }
}
