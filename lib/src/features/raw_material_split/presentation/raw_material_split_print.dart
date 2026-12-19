import '../../../core/api/mobile_api.dart';
import '../../../core/native_usb_printer.dart';
import '../../../core/print_service.dart';
import '../../../core/printing/progress_printer_option.dart';
import '../../gscale/gscale_mobile_app.dart' show PrintDeviceSelection, driverUrlForRs;
import '../models/raw_material_split_models.dart';

UsbRpsPrintRequest rawMaterialSplitPrintRequest(RawSplitRoll output) =>
    UsbRpsPrintRequest(
      epc: output.barcode,
      itemCode: output.itemCode,
      itemName: output.labelName,
      warehouse: output.warehouse,
      printer: 'godex',
      printMode: 'label',
      grossQty: double.parse(output.grossKg ?? output.kg),
      tareEnabled: output.grossKg != null,
      tareKg: double.parse(output.bobinaKg ?? '0'),
      unit: 'kg',
      labelKind: 'material_product',
      progressQty:
          output.lengthM == null ? null : double.tryParse(output.lengthM!),
      // Har doim 'm': Kotlin'dagi isMaterialSplit guard uzunliksiz eski
      // splitlarni ham yangi kichik-QR tartibga o'tkazadi. Uzunlik bo'lmasa
      // METRAJ qatori shunchaki chizilmaydi.
      progressUnit: 'm',
    );

ProgressPrinterOption rawSplitPrinter(PrintDeviceSelection device, String wifi) {
  if (device.transport.isBluetooth) {
    return ProgressPrinterOption.bluetooth(device.bluetoothPrinter!);
  }
  if (device.transport.isOffline) {
    return ProgressPrinterOption.offline(device.offlinePrinter!);
  }
  return ProgressPrinterOption(
    server: device.server,
    driverUrl: driverUrlForRs(device.server!),
    printerLabel: wifi,
    printer: wifi,
    printMode: 'label',
  );
}

Future<void> printRawSplitOutput(
    String splitId, RawSplitRoll output, ProgressPrinterOption printer) async {
  if (printer.transport.isLocal) {
    final response = await PrintService.printRps(
      rawMaterialSplitPrintRequest(output),
      printerProfile: printer.offlinePrinter,
      bluetoothPrinter: printer.bluetoothPrinter,
      transport: printer.transport,
    );
    if (!response.ok || response.status != 'done') {
      throw StateError('Printer natijani tasdiqlamadi');
    }
  } else {
    await MobileApi.instance.rawSplitPrint(
      splitId: splitId,
      barcode: output.barcode,
      driverUrl: printer.driverUrl,
      printer: printer.printer,
      printMode: 'label',
    );
  }
}
