import 'package:material_ui/material_ui.dart';

import '../../localization/urdu_aware_text.dart';

class CalendarPeriodHeader extends StatelessWidget {
  const CalendarPeriodHeader({
    super.key,
    required this.label,
    required this.onStep,
  });

  final String label;

  /// Receives -1 for the previous period and 1 for the next.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        IconButton(
          onPressed: () => onStep(-1),
          icon: Icon(Icons.chevron_left_rounded, color: color),
        ),
        Expanded(
          child: UrduAwareText(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        IconButton(
          onPressed: () => onStep(1),
          icon: Icon(Icons.chevron_right_rounded, color: color),
        ),
      ],
    );
  }
}
