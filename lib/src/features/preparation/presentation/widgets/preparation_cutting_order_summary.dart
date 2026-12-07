import 'package:flutter/material.dart';
import '../../../../core/formatters/quantity_formatters.dart';

final _thousands = RegExp(r'\B(?=(?:\d{3})+$)');

String preparationCuttingNumber(num value) {
  final parts = formatQuantity(value.toDouble(),
          decimalPlaces: 3, trimTrailingZeros: true)
      .split('.');
  parts[0] = parts[0].replaceAll(_thousands, '\u202f');
  return parts.join('.');
}

class PreparationCuttingOrderSummary extends StatelessWidget {
  const PreparationCuttingOrderSummary({
    super.key,
    required this.label,
    required this.lanes,
    required this.width,
    required this.metres,
  });

  final String label;
  final int lanes;
  final double width, metres;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = preparationCuttingNumber;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Text(
              '${n(lanes)} ta rulon · ${n(width)} mm'
              ' · ${lanes > 1 ? 'har biri ' : ''}${n(metres / lanes)} m',
              style: theme.textTheme.labelMedium),
          if (lanes > 1)
            Text('Shu bichimda jami: ${n(metres)} m',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
