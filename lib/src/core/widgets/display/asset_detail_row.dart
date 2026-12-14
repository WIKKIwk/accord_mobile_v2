import 'package:material_ui/material_ui.dart';

class AssetDetailRow extends StatelessWidget {
  const AssetDetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.fitValueOnOneLine = false,
    this.fixedLabelWidth,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool fitValueOnOneLine;
  final double? fixedLabelWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valueText = Text(
      value.trim().isEmpty ? '—' : value,
      textAlign: TextAlign.end,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
    final fitValue =
        fitValueOnOneLine && MediaQuery.textScalerOf(context).scale(14) <= 14;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: fixedLabelWidth == null
                ? const BoxConstraints(maxWidth: 100)
                : BoxConstraints.tightFor(width: fixedLabelWidth),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
          if (fixedLabelWidth == null) const SizedBox(width: 8),
          Expanded(
            child: fitValue
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: valueText,
                  )
                : valueText,
          ),
        ],
      ),
    );
  }
}
