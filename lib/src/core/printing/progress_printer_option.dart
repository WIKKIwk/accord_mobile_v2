import '../native_bluetooth_printer.dart';
import '../native_usb_printer.dart';
import '../print_transport.dart';
import 'printer_server.dart';

class ProgressPrinterOption {
  const ProgressPrinterOption({
    required this.server,
    required this.driverUrl,
    required this.printerLabel,
    this.printer = '',
    this.printMode = '',
  })  : transport = PrintTransport.wifi,
        offlinePrinter = null,
        bluetoothPrinter = null;

  ProgressPrinterOption.offline(UsbPrinterProfile profile)
      : server = null,
        driverUrl = offlineUsbDriverUrl,
        printerLabel = profile.displayName,
        transport = PrintTransport.offline,
        printer = profile.printer,
        printMode = profile.printMode,
        offlinePrinter = profile,
        bluetoothPrinter = null;

  ProgressPrinterOption.bluetooth(BluetoothPrinterProfile profile)
      : server = null,
        driverUrl = offlineUsbDriverUrl,
        printerLabel = profile.displayName,
        transport = PrintTransport.bluetooth,
        printer = profile.printer,
        printMode = profile.printMode,
        offlinePrinter = null,
        bluetoothPrinter = profile;

  final DiscoveredServer? server;
  final String driverUrl;
  final String printerLabel;
  final PrintTransport transport;
  final String printer;
  final String printMode;
  final UsbPrinterProfile? offlinePrinter;
  final BluetoothPrinterProfile? bluetoothPrinter;
}
