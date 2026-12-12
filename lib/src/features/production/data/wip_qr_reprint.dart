import '../../../core/api/mobile_api.dart';
import '../../../core/print_service.dart';
import '../../../core/printing/progress_printer_option.dart';

Future<String?> reprintWipQr({
  required AdminProgressBatch batch,
  required ProgressPrinterOption? printer,
}) async {
  if (printer == null) {
    throw StateError('Printer tanlanmadi yoki printer ulanmagan');
  }
  final prepared = await MobileApi.instance.adminProgressQrReprint(
    qrPayload: batch.qrPayload,
    progressBatchId: batch.batchId,
    driverUrl: printer.driverUrl,
    printer: printer.printer,
    printMode: printer.printMode,
    printTransport: printer.transport,
  );
  if (!prepared.ok) {
    final status = prepared.printStatus.trim();
    throw StateError(
      status.isEmpty ? 'Server WIP QR kodini chop etmadi' : status,
    );
  }
  if (printer.transport.isLocal) {
    final printJob = prepared.printJob;
    if (printJob == null) {
      throw StateError('WIP QR uchun local print ma’lumoti kelmadi');
    }
    final result = await PrintService.printRps(
      printJob,
      printerProfile: printer.offlinePrinter,
      bluetoothPrinter: printer.bluetoothPrinter,
      transport: printer.transport,
    );
    if (!result.ok) {
      throw StateError('Printer WIP QR kodini chop etmadi');
    }
  }
  return null;
}
