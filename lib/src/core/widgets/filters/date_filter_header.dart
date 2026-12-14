import 'package:material_ui/material_ui.dart';

class DateFilterHeader extends StatelessWidget {
  const DateFilterHeader({
    super.key,
    required this.title,
    required this.value,
    required this.actionLabel,
    required this.calendarOpen,
    required this.onToggle,
    this.compact = false,
    this.valueStyle,
  });

  final String title;
  final String value;
  final String actionLabel;
  final bool calendarOpen;
  final VoidCallback onToggle;
  final bool compact;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: compact ? 2 : 4),
              Text(value, style: valueStyle ?? theme.textTheme.titleLarge),
            ],
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: onToggle,
          style: FilledButton.styleFrom(
            minimumSize: Size(0, compact ? 40 : 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 14 : 16,
              vertical: compact ? 8 : 12,
            ),
          ),
          icon: Icon(
            calendarOpen
                ? Icons.keyboard_arrow_up_rounded
                : Icons.calendar_month_outlined,
          ),
          label: Text(actionLabel),
        ),
      ],
    );
  }
}
