import '../../../core/api/mobile_api.dart';
import '../../../core/print_service.dart';
import '../../../core/printing/progress_printer_option.dart';

Future<void> printOpeningWipBatch({
  required AdminOpeningWipBatch batch,
  required ProgressPrinterOption printer,
}) async {
  final result = await MobileApi.instance.adminPrintOpeningWip(
    batchId: batch.batchId,
    qrPayload: batch.qrPayload,
    driverUrl: printer.driverUrl,
    printer: printer.printer,
    printMode: printer.printMode,
    printCount: 1,
    printTransport: printer.transport,
  );
  if (!result.ok) {
    throw StateError(result.printStatus);
  }
  if (!printer.transport.isLocal) return;
  final printJob = result.printJob;
  if (printJob == null) {
    throw StateError('Opening WIP print job missing');
  }
  final localResult = await PrintService.printRps(
    printJob,
    printerProfile: printer.offlinePrinter,
    bluetoothPrinter: printer.bluetoothPrinter,
    transport: printer.transport,
  );
  if (!localResult.ok) {
    throw StateError(localResult.printerStatus);
  }
}
