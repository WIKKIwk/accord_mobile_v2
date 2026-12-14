import 'package:material_ui/material_ui.dart';

import '../../models/preparation_cutting_work.dart';
import 'preparation_cutting_order_summary.dart';

class PreparationCuttingOrderPicker extends StatelessWidget {
  const PreparationCuttingOrderPicker({
    super.key,
    required this.orders,
    required this.value,
    required this.unassignedLabel,
    required this.onChanged,
  });

  final List<PreparationCuttingOrder> orders;
  final String? value;
  final String unassignedLabel;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Rulon qaysi buyurtmaga?'),
        items: [
          DropdownMenuItem(value: '', child: Text(unassignedLabel)),
          for (final order in orders)
            DropdownMenuItem(
              value: order.id,
              child: Text(
                '${order.label} · ${preparationCuttingNumber(order.width)} mm',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      );
}
