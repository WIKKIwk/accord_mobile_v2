import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/urdu_aware_text.dart';
import '../../models/app_models.dart';

class DispatchRecordSummary extends StatelessWidget {
  const DispatchRecordSummary({
    super.key,
    required this.record,
    required this.showAcceptedQuantity,
  });

  final DispatchRecord record;
  final bool showAcceptedQuantity;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: UrduAwareText(
                  '${record.sentQty.toStringAsFixed(0)} ${record.uom}',
                  style: text.headlineMedium,
                ),
              ),
              const SizedBox(width: 12),
              Text(record.createdLabel, style: text.bodySmall),
            ],
          ),
          if (showAcceptedQuantity && record.acceptedQty > 0) ...[
            const SizedBox(height: 6),
            Text(
              context.l10n.acceptedQtyLabel(record.acceptedQty, record.uom),
              style: text.bodySmall,
            ),
          ],
          if (record.note.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(record.note, style: text.bodySmall),
          ],
        ],
      ),
    );
  }
}
