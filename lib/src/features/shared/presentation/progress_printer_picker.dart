import 'package:flutter/widgets.dart';

import '../../../core/printing/progress_printer_client.dart';
import '../../../core/printing/progress_printer_option.dart';
import '../../../core/printing/session_bluetooth_printer.dart';
import '../../gscale/gscale_mobile_app.dart'
    show
        PrintDeviceSelection,
        SavedPrintDevice,
        restoreLastPrintDevice,
        showPrintDevicePicker;

// Only screens opting in share their USB/Wi-Fi choice across scans.
// Bluetooth already has its own session cache.
({String scope, PrintDeviceSelection device})? _lastDevice;

Future<ProgressPrinterOption?> pickProgressPrinter(
  BuildContext context, {
  Future<String?> Function(BuildContext context)? driverUrlPicker,
  bool bluetoothOnly = false,
  bool useCachedBluetooth = true,
  String? cacheScope,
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

  final last = _lastDevice;
  if (!bluetoothOnly && last != null && last.scope == cacheScope) {
    final server = last.device.server;
    if (server != null) {
      final connected = await loadConnectedProgressPrinter(server);
      if (connected != null) return connected;
    } else {
      final saved = SavedPrintDevice.fromSelection(last.device);
      if (saved != null) {
        final usb = (await restoreLastPrintDevice(saved))?.offlinePrinter;
        if (usb != null) return ProgressPrinterOption.offline(usb);
      }
    }
    if (_lastDevice == last) _lastDevice = null;
  }

  final sessionBluetooth =
      useCachedBluetooth ? await SessionBluetoothPrinter.resolveCached() : null;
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
  if (selection.transport.isBluetooth) {
    final printer = selection.bluetoothPrinter;
    if (printer == null) {
      return null;
    }
    SessionBluetoothPrinter.remember(printer);
    return ProgressPrinterOption.bluetooth(printer);
  }
  final usb = selection.offlinePrinter;
  final server = selection.server;
  final printer = usb != null
      ? ProgressPrinterOption.offline(usb)
      : server != null
          ? await loadConnectedProgressPrinter(server)
          : null;
  if (cacheScope != null && printer != null) {
    _lastDevice = (scope: cacheScope, device: selection);
  }
  return printer;
}
