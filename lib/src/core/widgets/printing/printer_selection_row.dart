import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class PrinterSelectionRow extends StatelessWidget {
  const PrinterSelectionRow({
    super.key,
    required this.label,
    required this.showWifiSelector,
    required this.wifiPrinter,
    required this.onWifiChanged,
  });

  final String label;
  final bool showWifiSelector;
  final String wifiPrinter;
  final ValueChanged<String>? onWifiChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = onWifiChanged;
    return Row(
      children: [
        const Icon(Icons.print_outlined, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: UrduAwareText(
            'Printer: $label',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (showWifiSelector)
          DropdownButton<String>(
            value: wifiPrinter,
            onChanged: onChanged == null
                ? null
                : (value) {
                    if (value != null) onChanged(value);
                  },
            items: const [
              DropdownMenuItem(value: 'godex', child: UrduAwareText('GoDEX')),
              DropdownMenuItem(value: 'zebra', child: UrduAwareText('Zebra')),
            ],
          ),
      ],
    );
  }
}
