import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_localizations.dart';

class ProfileControlsToggle extends StatelessWidget {
  const ProfileControlsToggle({
    super.key,
    required this.buttonKey,
    required this.expanded,
    required this.onExpandedChanged,
  });

  final Key buttonKey;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return IconButton(
      key: buttonKey,
      tooltip: expanded
          ? l10n.adminText('profile.controls_close')
          : l10n.adminText('profile.controls_open'),
      onPressed: () => onExpandedChanged(!expanded),
      icon: AnimatedRotation(
        turns: expanded ? 0.5 : 0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
