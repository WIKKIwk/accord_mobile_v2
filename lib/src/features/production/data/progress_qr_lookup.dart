import '../../../core/api/mobile_api.dart';
import '../logic/progress_qr/lookup_policy.dart';

/// Try the original batch first. A five-digit paddon is also a candidate
/// after a batch error. WIP and raw materials require a missing or rejected
/// batch, even if a later lookup returns a different error.
Future<void> lookupProgressQr(
  String payload, {
  required void Function(AdminProgressQrReport report) onBatch,
  required void Function(AdminPaddonSnapshot report) onPaddon,
  required void Function(AdminOpeningWipRecord report) onOpeningWip,
  required Future<void> Function(AdminRawMaterialLookup report) onMaterial,
}) async {
  final api = MobileApi.instance;
  try {
    onBatch(await api.adminProgressQrReport(payload));
  } catch (error) {
    Object lookupError = error;
    if (isPaddonQrCandidate(payload)) {
      try {
        onPaddon(await api.adminPaddonQrReport(payload));
        return;
      } catch (fallback) {
        lookupError = preferredProgressQrError(lookupError, fallback);
      }
    }
    if (canLookUpOtherProductionSources(error)) {
      try {
        onOpeningWip(await api.adminOpeningWipQrReport(payload));
        return;
      } catch (fallback) {
        lookupError = preferredProgressQrError(lookupError, fallback);
      }
      try {
        await onMaterial(await api.adminRawMaterialLookup(barcode: payload));
        return;
      } catch (fallback) {
        lookupError = preferredProgressQrError(lookupError, fallback);
      }
    }
    throw lookupError;
  }
}
