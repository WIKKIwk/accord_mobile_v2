import 'package:material_ui/material_ui.dart';

enum _DetailStyle { compact, plain, emphasized }

/// Read-only label and value with a fixed label column.
class DetailInfoRow extends StatelessWidget {
  const DetailInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 104,
    this.padding = const EdgeInsets.only(bottom: 7),
    this.icon,
  }) : _style = _DetailStyle.compact;

  /// Trim whitespace and show a dash for missing values.
  const DetailInfoRow.plain({
    super.key,
    required this.label,
    required this.value,
  })  : labelWidth = 72,
        padding = const EdgeInsets.only(bottom: 6),
        icon = null,
        _style = _DetailStyle.plain;

  const DetailInfoRow.emphasized({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 82,
  })  : padding = const EdgeInsets.only(top: 7),
        icon = null,
        _style = _DetailStyle.emphasized;

  final String label;
  final String value;
  final double labelWidth;
  final EdgeInsetsGeometry padding;
  final IconData? icon;
  final _DetailStyle _style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final valueStyle = switch (_style) {
      _DetailStyle.compact => text.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: icon == null ? null : colors.onSurface,
        ),
      _DetailStyle.plain => text.bodyMedium,
      _DetailStyle.emphasized =>
        text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
    };
    final displayValue = _style == _DetailStyle.plain
        ? (value.trim().isEmpty ? '-' : value.trim())
        : value;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: colors.onSurfaceVariant),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight:
                    _style == _DetailStyle.emphasized ? FontWeight.w600 : null,
              ),
            ),
          ),
          Expanded(child: Text(displayValue, style: valueStyle)),
        ],
      ),
    );
  }
}
