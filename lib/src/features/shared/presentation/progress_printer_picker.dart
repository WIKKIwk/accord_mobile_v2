import 'package:flutter/widgets.dart';

import '../../../core/printing/progress_printer_client.dart';
import '../../../core/printing/progress_printer_option.dart';
import '../../../core/printing/session_bluetooth_printer.dart';
import '../../gscale/gscale_mobile_app.dart' show showPrintDevicePicker;

Future<ProgressPrinterOption?> pickProgressPrinter(
  BuildContext context, {
  Future<String?> Function(BuildContext context)? driverUrlPicker,
  bool bluetoothOnly = false,
  bool useCachedBluetooth = true,
}) async {
  if (driverUrlPicker != null) {
    final driverUrl = await driverUrlPicker(context);
    if (driverUrl == null) {
      return null;
    }
    return ProgressPrinterOption(
      server: null,
      driverUrl: driverUrl,
      printerLabel: 'RPS printer',
    );
  }

  final sessionBluetooth = useCachedBluetooth
      ? await SessionBluetoothPrinter.resolveCached()
      : null;
  if (sessionBluetooth != null) {
    return ProgressPrinterOption.bluetooth(sessionBluetooth);
  }
  if (!context.mounted) {
    return null;
  }

  final selection =
      await showPrintDevicePicker(context, bluetoothOnly: bluetoothOnly);
  if (selection == null) {
    return null;
  }
  if (selection.transport.isOffline) {
    final printer = selection.offlinePrinter;
    return printer == null ? null : ProgressPrinterOption.offline(printer);
  }
  if (selection.transport.isBluetooth) {
    final printer = selection.bluetoothPrinter;
    if (printer == null) {
      return null;
    }
    SessionBluetoothPrinter.remember(printer);
    return ProgressPrinterOption.bluetooth(printer);
  }
  final server = selection.server;
  if (server == null) {
    return null;
  }

  return loadConnectedProgressPrinter(server);
}
