import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/urdu_aware_text.dart';
import '../../logic/order_edit_error.dart';

Future<void> showOpenedOrderEditErrorDialog(
  BuildContext context, {
  required Object error,
  required String orderNumber,
  bool saving = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: UrduAwareText(
        saving ? 'Saqlash tasdiqlanmadi' : 'Buyurtmani tahrirlash ochilmadi',
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (orderNumber.trim().isNotEmpty) ...[
            UrduAwareText('Buyurtma №${orderNumber.trim()}'),
            const SizedBox(height: 12),
          ],
          UrduAwareText('Sabab', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(openedOrderEditErrorReason(error)),
          if (saving) ...[
            const SizedBox(height: 12),
            const UrduAwareText(
                'Kiritgan ma’lumotlaringiz shu oynada saqlanib turibdi.'),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const UrduAwareText('Tushunarli'),
        ),
      ],
    ),
  );
}
