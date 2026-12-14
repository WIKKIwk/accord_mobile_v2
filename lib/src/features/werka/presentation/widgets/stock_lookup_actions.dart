import 'package:material_ui/material_ui.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/localization/urdu_aware_text.dart';

class StockLookupActions extends StatelessWidget {
  const StockLookupActions({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => Navigator.of(
              context,
            ).pushReplacementNamed(AppRoutes.werkaStockEntryQrScan),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const UrduAwareText('Qayta scan'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const UrduAwareText('Ortga'),
          ),
        ),
      ],
    );
  }
}
