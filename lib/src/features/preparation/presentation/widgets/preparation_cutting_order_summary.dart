import 'package:material_ui/material_ui.dart';
import '../../../../core/formatters/quantity_formatters.dart';

final _thousands = RegExp(r'\B(?=(?:\d{3})+$)');

String preparationCuttingNumber(num value) => groupCuttingDigits(
    formatQuantity(value.toDouble(), decimalPlaces: 3, trimTrailingZeros: true));

String groupCuttingDigits(String value) {
  final parts = value.split('.');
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
    this.detailed = false,
    this.lengths,
    this.showTotal = true,
  });

  final String label;
  final int lanes;
  final double width, metres;
  final bool detailed, showTotal;
  final List<double>? lengths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = preparationCuttingNumber;
    final metresPerRoll = lengths?.map((m) => '${n(m)} m').join(' · ') ??
        '${n(metres / lanes)} m';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: detailed
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodySmall),
          if (detailed) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (caption, value) in [
                  ('Rulon soni', '${n(lanes)} ta'),
                  ('Rulon eni', '${n(width)} mm'),
                  (lengths == null ? 'Har bir rulon' : 'Kadrlar', metresPerRoll),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(caption, style: theme.textTheme.bodySmall),
                          Text(value, style: theme.textTheme.labelLarge),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ] else
            Text(
                '${n(lanes)} ta rulon · ${n(width)} mm'
                ' · ${lanes > 1 && lengths == null ? 'har biri ' : ''}$metresPerRoll',
                style: theme.textTheme.labelMedium),
          if (showTotal && lanes > 1) ...[
            if (detailed) const SizedBox(height: 4),
            Text(
              detailed
                  ? 'Jami metraj · ${n(metres)} m'
                  : 'Shu bichimda jami: ${n(metres)} m',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
