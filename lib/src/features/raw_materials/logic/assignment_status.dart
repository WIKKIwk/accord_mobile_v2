import '../../../core/api/mobile_api.dart';

AdminRawMaterialLookup rawMaterialLookupWithoutAssignment(
  AdminRawMaterialLookup detail,
) {
  return AdminRawMaterialLookup(
    barcode: detail.barcode,
    warehouse: detail.warehouse,
    itemCode: detail.itemCode,
    itemName: detail.itemName,
    itemGroup: detail.itemGroup,
    qty: detail.qty,
    uom: detail.uom,
    status: 'available',
    reservedOrderId: '',
    sourceReceiptId: detail.sourceReceiptId,
    isMetalayzer: detail.isMetalayzer,
  );
}

String scannedRawMaterialStatus(
  AdminRawMaterialLookup detail,
  AdminRawMaterialAssignment assignment,
) {
  if (assignment.consumedQty > 0) {
    return 'consumed';
  }
  final assignmentStatus = assignment.stockStatus.trim().toLowerCase();
  if (assignmentStatus.isNotEmpty) {
    return assignmentStatus;
  }
  return detail.status.trim().toLowerCase();
}

bool scannedRawMaterialCanBeUnlinked(
  AdminRawMaterialLookup detail,
  AdminRawMaterialAssignment assignment,
) {
  final status = scannedRawMaterialStatus(detail, assignment);
  return status.isEmpty || status == 'available';
}
