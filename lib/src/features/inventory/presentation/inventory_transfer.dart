import 'package:material_ui/material_ui.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../shared/models/inventory_movement_models.dart';

class InventoryTransferDraft {
  InventoryTransferDraft._(this.destination, List<InventoryAsset> assets)
      : _assets = List.unmodifiable(assets);

  final InventoryLocation destination;
  final List<InventoryAsset> _assets;
  final _idempotencyKey =
      'mobile:transfer:${DateTime.now().microsecondsSinceEpoch}';

  Future<InventoryTransfer> submit() =>
      MobileApi.instance.inventoryCreateTransfer(
        sourceWarehouseId: _assets.first.custodyWarehouseId,
        destinationWarehouseId: destination.warehouseId,
        assets: _assets,
        idempotencyKey: _idempotencyKey,
      );
}

Future<InventoryTransferDraft?> showInventoryTransfer(
  BuildContext context, {
  required List<InventoryAsset> assets,
  required List<InventoryLocation> locations,
  required Set<String> assignedWarehouseNames,
  required bool Function() isCurrent,
}) async {
  final first = assets.first;
  final destination = await showInventoryLocationPicker(
    context,
    title: 'Qabul qiluvchi ombor',
    locations: locations
        .where((location) =>
            location.isWarehouse &&
            location.active &&
            location.warehouseId != first.custodyWarehouseId)
        .toList(),
    emptyMessage: 'Boshqa ombor topilmadi',
  );
  if (!context.mounted || !isCurrent() || destination == null) return null;

  final source = first.custodyWarehouse;
  final internal = assignedWarehouseNames
          .contains(source.trim().toLowerCase()) &&
      assignedWarehouseNames.contains(destination.name.trim().toLowerCase());
  final explanation = internal
      ? 'Ikkala ombor ham sizga biriktirilgan. Mahsulot darhol '
          'qabul qiluvchi omborga ko‘chiriladi.'
      : 'Qabul qiluvchi tasdiqlamaguncha mahsulot manba omborda '
          'band holatda qoladi.';
  final quantity = formatQuantityWithUnit(
    assets.fold<double>(0, (total, asset) => total + asset.qty),
    first.uom,
    decimalPlaces: 3,
    trimTrailingZeros: true,
  );
  final selection =
      assets.length == 1 ? first.itemName : '${assets.length} ta rulon';
  final confirmed = await showM3ConfirmDialog(
    context: context,
    title: internal ? 'Ichki ko‘chirish' : 'Transfer so‘rovi',
    message:
        '$selection ($quantity)\n$source → ${destination.name}\n\n$explanation',
    cancelLabel: 'Bekor qilish',
    confirmLabel: internal ? 'Ko‘chirish' : 'So‘rov yuborish',
    verticalActions: true,
  );
  if (!context.mounted || !isCurrent() || confirmed != true) return null;

  return InventoryTransferDraft._(destination, assets);
}

Future<InventoryLocation?> showInventoryLocationPicker(
  BuildContext context, {
  required String title,
  required List<InventoryLocation> locations,
  required String emptyMessage,
}) {
  return showModalBottomSheet<InventoryLocation>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return FractionallySizedBox(
        heightFactor: 0.76,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: locations.isEmpty
                  ? Center(child: Text(emptyMessage))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                      itemCount: locations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (context, index) {
                        final location = locations[index];
                        final apparatus = location.apparatus
                            .map((item) => item.name)
                            .join(', ');
                        return ListTile(
                          key: ValueKey('inventory-location-${location.id}'),
                          leading: Icon(
                            location.isState
                                ? Icons.location_on_outlined
                                : Icons.warehouse_outlined,
                          ),
                          title: Text(location.name),
                          subtitle: apparatus.isEmpty ? null : Text(apparatus),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.pop(context, location),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    },
  );
}
