import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/preparation_models.dart';
import '../../models/preparation_production_models.dart';
import 'preparation_cutting_order_summary.dart';

class PreparationJournalCutCard extends StatelessWidget {
  const PreparationJournalCutCard({super.key, required this.cut});

  final PreparationJournalCut cut;

  @override
  Widget build(BuildContext context) {
    final order = cut.order;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Bichim #${cut.jobId}',
                style: Theme.of(context).textTheme.titleMedium),
            PreparationCuttingOrderSummary(
              label: 'Rejalashtirilgan',
              lanes: order.lanes,
              width: order.width,
              metres: order.metres,
            ),
            for (final parent in cut.parents)
              _roll(context, 'Keng rulon', parent),
            if (cut.outputs.isNotEmpty) ...[
              const Divider(),
              Text('Tasdiqlangan rulonlar',
                  style: Theme.of(context).textTheme.titleSmall),
              for (final output in cut.outputs)
                _roll(context, 'Bichilgan rulon', output),
            ],
          ],
        ),
      ),
    );
  }

  Widget _roll(
          BuildContext context, String title, PreparationJournalCutRoll roll) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
            '$title · ${preparationDisplay(roll.width)} mm × ${preparationDisplay(roll.metres)} m'),
        subtitle: Text([
          roll.barcode,
          if (roll.kg case final kg?) '${preparationDisplay(kg)} kg',
          if (roll.parentBarcode case final barcode?) 'Asl rulon: $barcode',
        ].join(' · ')),
        trailing: const Icon(Icons.qr_code),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                QrImageView(
                    data: roll.barcode,
                    size: 180,
                    backgroundColor: Colors.white),
                SelectableText(roll.barcode),
              ],
            ),
          ),
        ),
      );
}
