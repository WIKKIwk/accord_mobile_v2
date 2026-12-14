import 'package:material_ui/material_ui.dart';

import '../display/app_status_chip.dart';
import 'row_text.dart';

/// Settings with a dedicated control or a tappable current value.
class PreferenceRow extends StatelessWidget {
  const PreferenceRow({
    super.key,
    required this.title,
    required this.subtitle,
    required Widget trailing,
  })  : _trailing = trailing,
        _value = null,
        _onTap = null;

  const PreferenceRow.choice({
    super.key,
    required this.title,
    required this.subtitle,
    required String value,
    required VoidCallback onTap,
  })  : _trailing = null,
        _value = value,
        _onTap = onTap;

  final String title;
  final String subtitle;
  final Widget? _trailing;
  final String? _value;
  final VoidCallback? _onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final row = Row(
      children: [
        Expanded(child: RowText(title: title, subtitle: subtitle)),
        const SizedBox(width: 16),
        _trailing ??
            AppStatusChip(
              label: _value!,
              background: scheme.surfaceContainerHighest,
              textStyle: theme.textTheme.labelLarge,
            ),
      ],
    );
    if (_onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: _onTap,
      child: row,
    );
  }
}
